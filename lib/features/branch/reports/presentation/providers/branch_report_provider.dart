import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/branch_report_datasource.dart';

final branchReportDatasourceProvider = Provider<BranchReportDatasource>(
  (ref) => BranchReportDatasource(Supabase.instance.client),
);

class ReportPageState {
  final List<Map<String, dynamic>> rows;
  final int total;
  final Map<String, double> totals;
  final int page;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;

  const ReportPageState({
    this.rows = const [],
    this.total = 0,
    this.totals = const {},
    this.page = 1,
    this.isLoading = true,
    this.isLoadingMore = false,
    this.error,
  });

  bool get hasMore => rows.length < total;
  double t(String key) => totals[key] ?? 0;
}

/// (branchId, kind, from, to, search, weekday, counterId) — record, is liye
/// value-equality. counterId null = poori branch.
typedef ReportPageQuery = (
  String,
  String,
  DateTime,
  DateTime,
  String,
  int?,
  String?,
);

class ReportPageNotifier extends StateNotifier<ReportPageState> {
  final BranchReportDatasource _ds;
  final ReportPageQuery _q;

  ReportPageNotifier(this._ds, this._q) : super(const ReportPageState()) {
    load();
  }

  Future<ReportPage> _fetch(int page) => _ds.fetchPage(
    branchId: _q.$1,
    kind: _q.$2,
    from: _q.$3,
    to: _q.$4,
    search: _q.$5,
    weekday: _q.$6,
    counterId: _q.$7,
    page: page,
  );

  Future<void> load() async {
    state = const ReportPageState();
    try {
      final p = await _fetch(1);
      if (!mounted) return;
      state = ReportPageState(
        rows: p.rows,
        total: p.total,
        totals: p.totals,
        page: 1,
        isLoading: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = ReportPageState(isLoading: false, error: friendlyError(e));
    }
  }

  /// Scroll neeche pahunchne par agla page (server se) append karta hai.
  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    final next = state.page + 1;
    state = ReportPageState(
      rows: state.rows,
      total: state.total,
      totals: state.totals,
      page: state.page,
      isLoading: false,
      isLoadingMore: true,
    );
    try {
      final p = await _fetch(next);
      if (!mounted) return;
      state = ReportPageState(
        rows: [...state.rows, ...p.rows],
        total: p.total,
        totals: state.totals,
        page: next,
        isLoading: false,
      );
    } catch (_) {
      if (!mounted) return;
      state = ReportPageState(
        rows: state.rows,
        total: state.total,
        totals: state.totals,
        page: state.page,
        isLoading: false,
      );
    }
  }
}

final reportPageProvider = StateNotifierProvider.autoDispose
    .family<ReportPageNotifier, ReportPageState, ReportPageQuery>(
      (ref, q) =>
          ReportPageNotifier(ref.read(branchReportDatasourceProvider), q),
    );
