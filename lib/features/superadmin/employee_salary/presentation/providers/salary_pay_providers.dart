import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/service/realtime/table_changes_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/datasources/salary_pay_datasource.dart';
import '../../data/models/salary_pay_row.dart';

final salaryPayDatasourceProvider = Provider<SalaryPayDatasource>(
  (_) => SalaryPayDatasource(Supabase.instance.client),
);

/// (mahina, branchId) — branchId null = sab (head office); manager ke liye
/// uski apni branch.
typedef SalaryListKey = (DateTime, String?);

/// Chune hue mahine (pehla din) ki salary list.
final salaryPayListProvider =
    FutureProvider.autoDispose.family<List<SalaryPayRow>, SalaryListKey>((ref, key) {
  ref.watch(tableChangesProvider('employee_salary'));
  return ref
      .read(salaryPayDatasourceProvider)
      .fetchMonth(key.$1, branchId: key.$2);
});

final salaryCashInHandProvider = FutureProvider.autoDispose<double>((ref) {
  ref.watch(tableChangesProvider('head_office_cash_counter'));
  return ref.read(salaryPayDatasourceProvider).fetchCashInHand();
});

final salaryEarliestMonthProvider = FutureProvider.autoDispose<DateTime?>(
  (ref) => ref.read(salaryPayDatasourceProvider).fetchEarliestMonth(),
);
