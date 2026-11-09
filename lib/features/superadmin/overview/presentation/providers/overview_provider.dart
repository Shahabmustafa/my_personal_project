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

/// (branchId, days) — branchId null = All Branches; days 7 = Weekly, 30 = Monthly.
typedef ChartQuery = (String?, int);

final adminChartsProvider =
    FutureProvider.autoDispose.family<AdminCharts, ChartQuery>(
      (ref, q) => ref
          .watch(overviewDatasourceProvider)
          .fetchCharts(branchId: q.$1, days: q.$2),
    );
