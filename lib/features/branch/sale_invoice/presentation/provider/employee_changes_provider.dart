import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/model/sale_invoice_model.dart' show EmployeeLookupItem;

/// Remembers the fields of each `employee_salary` row that matter to the
/// salesman / manager dropdowns: commission %, user, branch, deleted_at.
///
/// `employee_salary` also stores running totals (total_sales, returns...)
/// that change on EVERY sale, so a plain "table changed" signal reloaded the
/// dropdowns after every sale. Only a change of the fields below is a real
/// employee change.
class EmployeeSignatures {
  final Map<String, String> _bySalaryId = {};

  static String _sig(
    Object? commission,
    Object? userId,
    Object? deletedAt,
    Object? branchId,
  ) {
    final c = commission is num
        ? commission.toDouble()
        : double.tryParse('$commission') ?? 0.0;
    return '$c|$userId|$deletedAt|$branchId';
  }

  /// Called after the employee list loaded, so the first realtime update of
  /// an already-known employee (e.g. totals only) is not treated as a change.
  void seed(Iterable<EmployeeLookupItem> items, String branchId) {
    for (final e in items) {
      _bySalaryId[e.id] = _sig(e.commissionPercent, e.userId, null, branchId);
    }
  }

  /// True when this realtime payload is a real employee change.
  bool isRealChange(PostgresChangePayload p) {
    if (p.eventType == PostgresChangeEvent.delete) {
      final id = p.oldRecord['id']?.toString();
      return id != null && _bySalaryId.remove(id) != null;
    }
    final r = p.newRecord;
    final id = r['id']?.toString();
    if (id == null) return false;
    final sig = _sig(
      r['commission_percent'],
      r['user_id'],
      r['deleted_at'],
      r['branch_id'],
    );
    final known = _bySalaryId[id];
    _bySalaryId[id] = sig;
    // Insert, or first time we see this row, or one of the fields changed.
    return p.eventType == PostgresChangeEvent.insert ||
        known == null ||
        known != sig;
  }
}

final employeeSignaturesProvider = Provider.family<EmployeeSignatures, String>((
  ref,
  branchId,
) {
  return EmployeeSignatures();
});

/// Ticks only when an employee of [branchId] really changed (added, removed,
/// commission / user changed). Server-side filtered by `branch_id`, so other
/// branches' sales never reach this client.
final employeeChangesProvider = StreamProvider.family<int, String>((
  ref,
  branchId,
) {
  final controller = StreamController<int>();
  if (branchId.isEmpty) {
    ref.onDispose(controller.close);
    return controller.stream;
  }

  final client = Supabase.instance.client;
  final signatures = ref.read(employeeSignaturesProvider(branchId));
  var tick = 0;
  Timer? debounce;

  final channel = client
      .channel('employee-changes:$branchId')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'employee_salary',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'branch_id',
          value: branchId,
        ),
        callback: (p) {
          if (!signatures.isRealChange(p)) return;
          debounce?.cancel();
          debounce = Timer(const Duration(milliseconds: 400), () {
            if (!controller.isClosed) controller.add(++tick);
          });
        },
      )
      .subscribe();

  ref.onDispose(() {
    debounce?.cancel();
    client.removeChannel(channel);
    controller.close();
  });
  return controller.stream;
});
