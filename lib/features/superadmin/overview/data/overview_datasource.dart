import 'package:flutter/material.dart' show DateTimeRange;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_charts.dart';

/// SuperAdmin dashboard — sab high-level numbers ek jagah.
class OverviewStats {
  final int totalArticles;
  final int totalBranches;

  /// Aaj ka profit (RPC `superadmin_dashboard_stats` se, server-side).
  final double todayProfit;

  /// Aaj sab branches ki sale / expense ka total.
  final double todaySale;
  final double todayExpense;

  /// Aaj ki sale har branch ke hisaab se — sab active branches, jin ki sale
  /// nahi hui wo 0 ke sath (bar graph ke liye).
  final List<BranchSaleToday> todaySaleByBranch;

  /// Sab se zyada bikne wala article.
  final TopArticle? topArticle;

  const OverviewStats({
    this.totalArticles = 0,
    this.totalBranches = 0,
    this.todayProfit = 0,
    this.todaySale = 0,
    this.todayExpense = 0,
    this.todaySaleByBranch = const [],
    this.topArticle,
  });
}

class TopArticle {
  final String productId;
  final String articleName;
  final int quantity;
  final double amount;
  const TopArticle({
    required this.productId,
    required this.articleName,
    required this.quantity,
    required this.amount,
  });
}

class BranchSaleToday {
  final String branchId;
  final String branchName;
  final double amount;
  final int invoiceCount;

  const BranchSaleToday({
    required this.branchId,
    required this.branchName,
    required this.amount,
    required this.invoiceCount,
  });
}

class OverviewDatasource {
  final SupabaseClient _client;
  OverviewDatasource(this._client);

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    return 0.0;
  }

  static int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  /// Karachi (UTC+5) calendar date ke liye din ki shuruat ka UTC instant.
  static String _startOfTodayUtc() {
    final now = DateTime.now();
    return DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(hours: 5)).toIso8601String();
  }

  /// Agle din ki shuruat — "aaj" ki upper bound, taake aane wale dino ke
  /// records aaj ki sale mein na jud jayen (Sale Summary ke barabar).
  static String _startOfTomorrowUtc() {
    final now = DateTime.now();
    return DateTime.utc(
      now.year,
      now.month,
      now.day + 1,
    ).subtract(const Duration(hours: 5)).toIso8601String();
  }

  Future<OverviewStats> fetchStats() async {
    final todayUtc = _startOfTodayUtc();
    final tomorrowUtc = _startOfTomorrowUtc();

    // Counts, sums, profit, weekly series, top article — sab ek RPC call
    // mein server-side aggregate hote hain (indexes ke sath), poori tables
    // client tak fetch nahi hoti.
    final results = await Future.wait<dynamic>([
      _client.rpc('superadmin_dashboard_stats'),
      _client
          .from('sale_invoices')
          .select('total_amount, branch_id, branches(branch_name)')
          .gte('created_at', todayUtc)
          .lt('created_at', tomorrowUtc),
      _client
          .from('branches')
          .select('id, branch_name')
          .isFilter('deleted_at', null)
          .eq('status', 'active')
          .order('branch_name'),
      _client
          .from('expense_entries')
          .select('amount')
          .isFilter('deleted_at', null)
          .gte('created_at', todayUtc)
          .lt('created_at', tomorrowUtc),
      _client
          .from('sale_returns')
          .select('total_amount, branch_id')
          .gte('created_at', todayUtc)
          .lt('created_at', tomorrowUtc),
      _client
          .from('sale_exchanges')
          .select('difference_amount, branch_id')
          .gte('created_at', todayUtc)
          .lt('created_at', tomorrowUtc),
    ]);

    final extras = results[0] as Map<String, dynamic>? ?? const {};
    final todayInvoices = results[1] as List<dynamic>;
    final branches = results[2] as List<dynamic>;
    final todayExpense = (results[3] as List<dynamic>)
        .fold<double>(0, (s, r) => s + _toDouble((r as Map)['amount']));

    final perBranch = <String, BranchSaleToday>{
      for (final b in branches)
        (b as Map)['id'] as String: BranchSaleToday(
          branchId: b['id'] as String,
          branchName: b['branch_name'] as String? ?? 'Branch',
          amount: 0,
          invoiceCount: 0,
        ),
    };
    for (final r in todayInvoices) {
      final m = r as Map<String, dynamic>;
      final bid = m['branch_id'] as String? ?? '';
      final branchName =
          (m['branches'] as Map<String, dynamic>?)?['branch_name'] as String?;
      final amt = _toDouble(m['total_amount']);
      final existing = perBranch[bid];
      perBranch[bid] = BranchSaleToday(
        branchId: bid,
        branchName: branchName ?? existing?.branchName ?? 'Branch',
        amount: (existing?.amount ?? 0) + amt,
        invoiceCount: (existing?.invoiceCount ?? 0) + 1,
      );
    }

    // Net sale = invoices − returns + exchange ka farq (customer ne jo extra
    // diya / wapas liya). Card aur bar graph dono yahi net amount dikhate hain.
    void adjust(String? bid, double delta) {
      final existing = perBranch[bid ?? ''];
      if (existing == null) return;
      perBranch[bid!] = BranchSaleToday(
        branchId: existing.branchId,
        branchName: existing.branchName,
        amount: existing.amount + delta,
        invoiceCount: existing.invoiceCount,
      );
    }

    for (final r in results[4] as List<dynamic>) {
      final m = r as Map<String, dynamic>;
      adjust(m['branch_id'] as String?, -_toDouble(m['total_amount']));
    }
    for (final r in results[5] as List<dynamic>) {
      final m = r as Map<String, dynamic>;
      adjust(m['branch_id'] as String?, _toDouble(m['difference_amount']));
    }

    final todayByBranch = perBranch.values.toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    final topRaw = extras['top_article'] as Map<String, dynamic>?;
    final topArticle = topRaw == null
        ? null
        : TopArticle(
            productId: '${topRaw['product_id']}',
            articleName: '${topRaw['article_name'] ?? '—'}',
            quantity: _toInt(topRaw['quantity']),
            amount: _toDouble(topRaw['amount']),
          );

    return OverviewStats(
      totalArticles: _toInt(extras['total_articles']),
      totalBranches: _toInt(extras['total_branches']),
      todayProfit: _toDouble(extras['today_profit']),
      todaySale: todayByBranch.fold<double>(0, (s, b) => s + b.amount),
      todayExpense: todayExpense,
      todaySaleByBranch: todayByBranch,
      topArticle: topArticle,
    );
  }

  /// Dashboard graphs: [branchId] null = sab branches, [days] 7 = Weekly,
  /// 30 = Monthly, ya [range] (dono din shamil). Sab aggregation server-side
  /// RPC mein hoti hai.
  Future<AdminCharts> fetchCharts({
    String? branchId,
    int days = 7,
    DateTimeRange? range,
    String? counterId,
  }) async {
    String day(DateTime d) => d.toIso8601String().substring(0, 10);
    final res = await _client.rpc(
      'admin_dashboard_charts',
      params: {
        'p_branch_id': branchId,
        'p_days': days,
        if (counterId != null) 'p_counter_id': counterId,
        if (range != null) ...{
          'p_from': day(range.start),
          'p_to': day(range.end),
        },
      },
    );
    return AdminCharts.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Branch Reports: [from]..[to] (dono din shamil) ka poora detail, bina top-N
  /// limit ke. RPC `branch_report_range` (branch_report_range_migration.sql).
  Future<AdminCharts> fetchReportRange({
    String? branchId,
    required DateTime from,
    required DateTime to,
  }) async {
    String d(DateTime x) =>
        '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    final res = await _client.rpc(
      'branch_report_range',
      params: {'p_branch_id': branchId, 'p_from': d(from), 'p_to': d(to)},
    );
    return AdminCharts.fromJson(Map<String, dynamic>.from(res as Map));
  }
}
