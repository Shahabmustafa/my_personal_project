import 'dart:async';

import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';
import '../../../../branch/branch_counters/presentation/branch_counter_providers.dart'
    show branchCountersProvider, myCounterIdProvider;
import '../../../../branch/shared/current_branch_provider.dart';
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

/// Dashboard charts RPC.
///
///  * Called ONCE per open / filter change: filter changes are debounced, and
///    a run that was replaced while waiting never reaches the server.
///  * A counter manager's numbers are counter-scoped. Their counter id is not
///    known until the branch counters load, so we wait for them first instead
///    of calling once unfiltered and again with the counter.
///  * `retry` is off: the RPC is heavy, and Riverpod 3's automatic retry
///    (up to 10x) turned one statement timeout into a burst of failing calls.
///    The Refresh / Retry buttons are the only way to call again.
final adminChartsProvider = FutureProvider.autoDispose
    .family<AdminCharts, ChartQuery>((ref, q) async {
      var replaced = false;
      ref.onDispose(() => replaced = true);

      final user = ref.watch(authProvider).user;
      final branchId = ref.watch(currentBranchIdProvider);
      final countersReady = (user?.isManager ?? false) && branchId.isNotEmpty
          ? ref.watch(branchCountersProvider(branchId).future)
          : null;
      ref.watch(myCounterIdProvider);
      final datasource = ref.watch(overviewDatasourceProvider);

      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (countersReady != null) {
        try {
          await countersReady;
        } catch (_) {
          // Counters failed to load: fall back to the unfiltered call, as
          // before (myCounterIdProvider is null without counters).
        }
      }
      // Newer filter / counter arrived meanwhile: that run will do the call.
      if (replaced) return Completer<AdminCharts>().future;

      return datasource.fetchCharts(
        branchId: q.$1,
        days: q.$2,
        range: q.$3,
        // Counter par assign manager ko sirf apne counter ke graphs.
        counterId: ref.read(myCounterIdProvider),
      );
    }, retry: (_, _) => null);

/// (branchId, from, to) — Branch Reports ka date-range data.
typedef ReportRangeQuery = (String?, DateTime, DateTime);

final reportRangeProvider =
    FutureProvider.autoDispose.family<AdminCharts, ReportRangeQuery>(
      (ref, q) => ref
          .watch(overviewDatasourceProvider)
          .fetchReportRange(branchId: q.$1, from: q.$2, to: q.$3),
    );
