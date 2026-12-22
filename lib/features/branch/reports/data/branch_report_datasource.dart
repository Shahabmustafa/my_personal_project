import 'package:supabase_flutter/supabase_flutter.dart';

/// RPC `branch_report_page` ka ek page: total row count, poore filtered data
/// ke totals (cards / footer ke liye) aur sirf is page ki rows.
class ReportPage {
  final int total;
  final Map<String, double> totals;
  final List<Map<String, dynamic>> rows;
  const ReportPage({
    this.total = 0,
    this.totals = const {},
    this.rows = const [],
  });
}

class BranchReportDatasource {
  final SupabaseClient _client;
  BranchReportDatasource(this._client);

  static const pageSize = 100;

  static String _d(DateTime x) =>
      '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';

  /// Server-side pagination — [page] 1 se shuru, har page [pageSize] rows.
  Future<ReportPage> fetchPage({
    required String kind,
    required String branchId,
    required DateTime from,
    required DateTime to,
    String search = '',
    int? weekday,
    String? counterId,
    required int page,
  }) async {
    final res = await _client.rpc(
      'branch_report_page',
      params: {
        'p_kind': kind,
        'p_branch_id': branchId.isEmpty ? null : branchId,
        'p_from': _d(from),
        'p_to': _d(to),
        'p_search': search.isEmpty ? null : search,
        'p_weekday': weekday,
        'p_limit': pageSize,
        'p_offset': (page - 1) * pageSize,
        if (counterId != null) 'p_counter_id': counterId,
      },
    );
    final m = Map<String, dynamic>.from(res as Map);
    final totals = <String, double>{
      for (final e in Map<String, dynamic>.from(m['totals'] as Map).entries)
        if (e.value is num) e.key: (e.value as num).toDouble(),
    };
    return ReportPage(
      total: (m['total'] as num? ?? 0).toInt(),
      totals: totals,
      rows: [
        for (final r in (m['rows'] as List? ?? const []))
          Map<String, dynamic>.from(r as Map),
      ],
    );
  }
}
