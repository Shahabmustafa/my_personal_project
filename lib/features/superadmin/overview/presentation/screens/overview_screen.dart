import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/admin_charts.dart';
import '../../data/overview_datasource.dart';
import '../providers/overview_provider.dart';
import '../widgets/admin_dashboard_charts.dart';
import '../widgets/dashboard_panels.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/error_view.dart';

class OverviewScreen extends ConsumerStatefulWidget {
  const OverviewScreen({super.key});

  @override
  ConsumerState<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends ConsumerState<OverviewScreen> {
  static const _accent = AppColors.lightPrimary;

  /// Upar ke cards aur graphs ki custom date range; null = aaj.
  DateTimeRange? _range;

  Future<void> _pickDate({required bool isStart}) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await pickDashboardRange(
      context,
      current: _range ?? DateTimeRange(start: today, end: today),
      isStart: isStart,
    );
    if (picked != null && mounted) setState(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final today = DateUtils.dateOnly(DateTime.now());
    final baseAsync = ref.watch(overviewStatsProvider);
    // Custom range par sale, profit, expense, branch aur top article usi
    // range ke (analytics wala RPC); articles/branches ki ginti waisi hi.
    final chartsQuery = (null, 1, range) as ChartQuery;
    final chartsAsync = range == null
        ? null
        : ref.watch(adminChartsProvider(chartsQuery));
    final statsAsync = chartsAsync == null
        ? baseAsync
        : baseAsync.when(
            loading: () => const AsyncValue<OverviewStats>.loading(),
            error: AsyncValue<OverviewStats>.error,
            data: (base) =>
                chartsAsync.whenData((c) => _rangeStats(base, c)),
          );

    void reload() {
      ref.invalidate(overviewStatsProvider);
      if (range != null) ref.invalidate(adminChartsProvider(chartsQuery));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: RefreshIndicator(
        onRefresh: () async {
          reload();
          await ref.read(overviewStatsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dashboard',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Overview of all branches',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF8A8FA3),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: reload,
                  icon: const AppIcon(AppIcons.refresh, size: 18, color: _accent),
                  tooltip: 'Refresh',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DashboardDateField(
                  label: 'Start Date',
                  value: range?.start ?? today,
                  highlighted: range != null,
                  onTap: () => _pickDate(isStart: true),
                ),
                DashboardDateField(
                  label: 'End Date',
                  value: range?.end ?? today,
                  highlighted: range != null,
                  onTap: () => _pickDate(isStart: false),
                ),
                if (range != null)
                  TextButton.icon(
                    onPressed: () => setState(() => _range = null),
                    icon: const AppIcon(AppIcons.clear, size: 16),
                    label: const Text('Today'),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            statsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.only(top: 80),
                child: AppLoading(),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Center(
                  child: Column(
                    children: [
                      const AppIcon(
                        AppIcons.errorOutline,
                        color: Colors.redAccent,
                        size: 44,
                      ),
                      const SizedBox(height: 10),
                      ErrorView(error: e, onRetry: reload),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: reload,
                        icon: const AppIcon(AppIcons.refresh, size: 16),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (s) => _Content(stats: s, range: range),
            ),
          ],
        ),
      ),
    );
  }
}

OverviewStats _rangeStats(OverviewStats base, AdminCharts c) => OverviewStats(
  totalArticles: base.totalArticles,
  totalBranches: base.totalBranches,
  todaySale: c.sum((p) => p.netSale),
  todayProfit: c.sum((p) => p.profit),
  todayExpense: c.sum((p) => p.cashOut),
  todaySaleByBranch: [
    for (final b in c.branches)
      BranchSaleToday(
        branchId: b.id,
        branchName: b.name,
        amount: b.netSale,
        invoiceCount: b.invoices.round(),
      ),
  ],
  topArticle: c.topSelling.isEmpty
      ? null
      : TopArticle(
          productId: '',
          articleName: c.topSelling.first.name,
          quantity: c.topSelling.first.quantity.round(),
          amount: c.topSelling.first.amount,
        ),
);

class _Content extends StatelessWidget {
  /// Custom range ho to [stats] ke "today" wale figures us range ke hain.
  final OverviewStats stats;
  final DateTimeRange? range;
  const _Content({required this.stats, this.range});

  @override
  Widget build(BuildContext context) {
    final period = range == null
        ? 'Today'
        : '${dashboardDate(range!.start)} - ${dashboardDate(range!.end)}';
    final branches = DashSalesTable(
      rows: [
        for (final b in stats.todaySaleByBranch)
          (name: b.branchName, invoices: b.invoiceCount, amount: b.amount),
      ],
      title: 'Sale by branch',
      period: period,
      nameHeader: 'Branch',
      emptyText: 'No branches',
    );
    final a = stats.topArticle;
    final top = DashTopArticle(
      article: a == null
          ? null
          : (name: a.articleName, quantity: a.quantity, amount: a.amount),
      period: period,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashSummaryStrip(
          items: [
            ('Sale', dashPkr(stats.todaySale)),
            ('Expense', dashPkr(stats.todayExpense)),
            ('Profit', dashPkr(stats.todayProfit)),
            ('Branches', '${stats.totalBranches}'),
            ('Articles', '${stats.totalArticles}'),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) => box.maxWidth < 820
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [branches, const SizedBox(height: 16), top],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: branches),
                    const SizedBox(width: 16),
                    Expanded(child: top),
                  ],
                ),
        ),
        const SizedBox(height: 24),
        const AdminDashboardCharts(),
      ],
    );
  }
}
