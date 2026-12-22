import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../branch_counters/data/counter_filter.dart';
import '../../../../superadmin/branch_target/data/branch_target_datasource.dart';

class BranchOverviewDatasource {
  final SupabaseClient _client;
  BranchOverviewDatasource(this._client);

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  Future<int> fetchArticleCount(String branchId) async {
    if (branchId.isEmpty) return 0;
    final res = await _client
        .from('branch_stock_inventory')
        .select('id')
        .eq('branch_id', branchId);
    return (res as List).length;
  }

  Future<int> fetchSalesmanCount(String branchId) async {
    if (branchId.isEmpty) return 0;
    final res = await _client
        .from('employee_salary')
        .select('id, users!inner(role)')
        .isFilter('deleted_at', null)
        .eq('branch_id', branchId)
        .eq('users.role', 'salesman');
    return (res as List).length;
  }

  /// Aaj ke din ka branch_cash_counter row — total_sale aur expense
  /// dono yahan se milte hain (nightly cron se banta hai).
  Future<({double todaySale, double todayExpense})> fetchTodayCounter(
    String branchId, {
    String? counterId,
  }) async {
    if (branchId.isEmpty) return (todaySale: 0.0, todayExpense: 0.0);
    final todayUtc = _startOfTodayUtc();
    final tomorrowUtc = _startOfTomorrowUtc();
    // Counter par assign manager ho to sirf us counter ka hisaab.
    final orFilter = counterId == null
        ? null
        : await counterOrFilter(_client, branchId, counterId);
    var cashQ = _client
        .from('branch_cash_counter')
        .select('total_sale, expense')
        .eq('branch_id', branchId)
        .gte('created_at', todayUtc)
        .lt('created_at', tomorrowUtc);
    // branch_cash_counter par counter_id hamesha bhara hota hai.
    if (counterId != null) cashQ = cashQ.eq('counter_id', counterId);
    var retQ = _client
        .from('sale_returns')
        .select('total_amount')
        .eq('branch_id', branchId)
        .gte('created_at', todayUtc)
        .lt('created_at', tomorrowUtc);
    var excQ = _client
        .from('sale_exchanges')
        .select('difference_amount')
        .eq('branch_id', branchId)
        .gte('created_at', todayUtc)
        .lt('created_at', tomorrowUtc);
    if (orFilter != null) {
      retQ = retQ.or(orFilter);
      excQ = excQ.or(orFilter);
    }
    final results = await Future.wait<dynamic>([cashQ, retQ, excQ]);

    // Aaj ki saari counter rows (branch ke har counter ki ek) ka total.
    final counterRows = results[0] as List<dynamic>;
    if (counterRows.isEmpty) return (todaySale: 0.0, todayExpense: 0.0);
    double sumOf(String k) =>
        counterRows.fold<double>(0, (s, r) => s + _toDouble((r as Map)[k]));

    // Net sale = sale − returns + exchange ka farq (admin dashboard jaisa).
    final returns = (results[1] as List<dynamic>).fold<double>(
      0,
      (s, r) => s + _toDouble((r as Map)['total_amount']),
    );
    final exchangeDiff = (results[2] as List<dynamic>).fold<double>(
      0,
      (s, r) => s + _toDouble((r as Map)['difference_amount']),
    );

    return (
      todaySale: sumOf('total_sale') - returns + exchangeDiff,
      todayExpense: sumOf('expense'),
    );
  }

  /// Aaj ka din (Pakistan time, UTC+5) shuru hone ka waqt, UTC mein.
  static String _startOfTodayUtc() {
    final now = DateTime.now();
    return DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(hours: 5)).toIso8601String();
  }

  /// Agle din ki shuruat (UTC mein) — "aaj" ki upper bound.
  static String _startOfTomorrowUtc() {
    final now = DateTime.now();
    return DateTime.utc(
      now.year,
      now.month,
      now.day + 1,
    ).subtract(const Duration(hours: 5)).toIso8601String();
  }

  /// Aaj ka sale target (Rs.) — admin "Branch Target" screen se din-wise set
  /// hota hai. 0 = aaj ka target set nahi.
  Future<double> fetchTodayTarget(String branchId) async {
    if (branchId.isEmpty) return 0.0;
    final res = await _client
        .from('branch_daily_targets')
        .select('amount')
        .eq('branch_id', branchId)
        .eq('target_date', BranchTargetDatasource.dateKey(DateTime.now()))
        .maybeSingle();
    if (res == null) return 0.0;
    return _toDouble(res['amount']);
  }
}
