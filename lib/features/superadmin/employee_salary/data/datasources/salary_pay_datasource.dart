import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/salary_pay_row.dart';

String _date(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-01';

class SalaryPayDatasource {
  final SupabaseClient _client;
  SalaryPayDatasource(this._client);

  Future<List<SalaryPayRow>> fetchMonth(DateTime month,
      {String? branchId}) async {
    final res = await _client.rpc('employee_salary_pay_list', params: {
      'p_month': _date(month),
      'p_branch_id': (branchId == null || branchId.isEmpty) ? null : branchId,
    });
    return [
      for (final r in res as List)
        SalaryPayRow.fromMap((r as Map).cast<String, dynamic>()),
    ];
  }

  /// Sab se purana employee account kis mahine bana (pehla din) — us se pehle
  /// ke mahine dikhane ka faida nahi.
  Future<DateTime?> fetchEarliestMonth() async {
    final res =
        await _client.from('employee_salary').select('users(created_at)').isFilter('deleted_at', null);
    DateTime? min;
    for (final r in res as List) {
      final c = ((r as Map)['users'] as Map?)?['created_at'] as String?;
      if (c == null) continue;
      final d = DateTime.parse(c).toLocal();
      if (min == null || d.isBefore(min)) min = d;
    }
    return min == null ? null : DateTime(min.year, min.month, 1);
  }

  /// Aaj ka head office cash in hand.
  Future<double> fetchCashInHand() async {
    final res = await _client.rpc('get_or_create_ho_counter');
    final row = res is List ? res.first : res;
    final v = (row as Map)['net_amount'];
    return v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
  }

  /// Advance dena — expense ban jata hai (head office admin ho to HO cash se).
  Future<void> giveAdvance(
          String employeeSalaryId, double amount, String? note) =>
      _client.rpc('give_salary_advance', params: {
        'p_employee_salary_id': employeeSalaryId,
        'p_amount': amount,
        'p_note': (note == null || note.trim().isEmpty) ? null : note.trim(),
      });

  /// Is employee ke saare advances (naye pehle).
  Future<List<SalaryAdvanceEntry>> fetchAdvances(String employeeSalaryId) async {
    final res = await _client
        .from('expense_entries')
        .select('id, amount, note, created_at, paid_by_head_office, settled_payment_id')
        .eq('employee_salary_id', employeeSalaryId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);
    return [
      for (final r in res as List)
        SalaryAdvanceEntry.fromMap((r as Map).cast<String, dynamic>()),
    ];
  }

  Future<void> pay(String employeeSalaryId, DateTime month) =>
      _client.rpc('pay_employee_salary', params: {
        'p_employee_salary_id': employeeSalaryId,
        'p_month': _date(month),
      });
}
