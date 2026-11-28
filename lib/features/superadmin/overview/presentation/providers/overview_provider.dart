import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/admin_charts.dart';
import '../../data/overview_datasource.dart';

final overviewDatasourceProvider = Provider<OverviewDatasource>(
  (ref) => OverviewDatasource(Supabase.instance.client),
);

final overviewStatsProvider = FutureProvider.autoDispose<OverviewStats>(
  (ref) => ref.watch(overviewDatasourceProvider).fetchStats(),
);

/// (branchId, days, range) — branchId null = All Branches; days 7 = Weekly,
/// 30 = Monthly. range set ho (Start/End Date) to days ki jagah wahi chalta hai.
typedef ChartQuery = (String?, int, DateTimeRange?);

final adminChartsProvider =
    FutureProvider.autoDispose.family<AdminCharts, ChartQuery>(
      (ref, q) => ref
          .watch(overviewDatasourceProvider)
          .fetchCharts(branchId: q.$1, days: q.$2, range: q.$3),
    );

/// (branchId, from, to) — Branch Reports ka date-range data.
typedef ReportRangeQuery = (String?, DateTime, DateTime);

final reportRangeProvider =
    FutureProvider.autoDispose.family<AdminCharts, ReportRangeQuery>(
      (ref, q) => ref
          .watch(overviewDatasourceProvider)
          .fetchReportRange(branchId: q.$1, from: q.$2, to: q.$3),
    );
