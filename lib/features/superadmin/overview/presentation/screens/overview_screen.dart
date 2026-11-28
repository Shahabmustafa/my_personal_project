import 'package:safishoe_app/core/color/app_color.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/admin_charts.dart';
import '../../data/overview_datasource.dart';
import '../providers/overview_provider.dart';
import '../widgets/admin_dashboard_charts.dart';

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
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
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
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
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
            const SizedBox(height: 14),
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
            const SizedBox(height: 20),
            statsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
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

  String _pkr(double v) {
    final s = v.toStringAsFixed(0);
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return 'PKR $buf';
  }

  @override
  Widget build(BuildContext context) {
    final cards = <_StatCardData>[
      _StatCardData(
        range == null ? "Today's Sale" : 'Sale',
        _pkr(stats.todaySale),
        AppIcons.paymentsOutlined,
        const Color(0xFF2E7D32),
      ),
      _StatCardData(
        range == null ? "Today's Expense" : 'Expense',
        _pkr(stats.todayExpense),
        AppIcons.accountBalanceWalletOutlined,
        const Color(0xFFE56A00),
      ),
      _StatCardData(
        range == null ? "Today's Profit" : 'Profit',
        _pkr(stats.todayProfit),
        AppIcons.savingsOutlined,
        const Color(0xFF00796B),
      ),
      _StatCardData(
        'Total Branches',
        '${stats.totalBranches}',
        AppIcons.apartmentOutlined,
        const Color(0xFF00838F),
      ),
      _StatCardData(
        'Total Articles',
        '${stats.totalArticles}',
        AppIcons.inventory2Outlined,
        AppColors.lightPrimary,
      ),
    ];

    final period = range == null
        ? ''
        : '${dashboardDate(range!.start)} - ${dashboardDate(range!.end)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (ctx, c) {
            final w = c.maxWidth;
            // Wide screen par ek row mein 3 cards (6 cards = 3 + 3).
            final cols = w > 820
                ? 3
                : w > 520
                ? 2
                : 1;
            const gap = 16.0;
            final cardW = (w - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final d in cards)
                  SizedBox(
                    width: cardW,
                    child: _StatCard(data: d),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 28),
        _TodayBranchSaleChart(
          rows: stats.todaySaleByBranch,
          title: range == null
              ? "Today's Sale — All Branches"
              : 'Sale — All Branches ($period)',
        ),
        const SizedBox(height: 20),
        _TopArticleCard(
          article: stats.topArticle,
          title: range == null
              ? 'Top Selling Article'
              : 'Top Selling Article ($period)',
        ),
        const SizedBox(height: 20),
        _TodayByBranch(
          rows: stats.todaySaleByBranch,
          title: range == null
              ? "Today's Sale — Branch Wise"
              : 'Sale — Branch Wise ($period)',
        ),
        const SizedBox(height: 28),
        const AdminDashboardCharts(),
      ],
    );
  }
}

final _chartCardDecoration = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(14),
  boxShadow: [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.05),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ],
);

/// Aaj ki sale har branch ki — Jan Ghani branch dashboard jaise green
/// gradient bars.
class _TodayBranchSaleChart extends StatelessWidget {
  final List<BranchSaleToday> rows;
  final String title;
  const _TodayBranchSaleChart({required this.rows, required this.title});

  static const _barTop = Color(0xFF3B9A5E);
  static const _barBottom = Color(0xFF8ED4AA);
  static const _axis = Color(0xFFD1D5DB);
  static const _axisLabel = Color(0xFF9CA3AF);

  static String _pkrShort(double v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    return v.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final total = rows.fold<double>(0, (s, r) => s + r.amount);
    final maxVal = rows.fold<double>(0, (a, r) => r.amount > a ? r.amount : a);
    // Return zyada ho to net sale minus mein ja sakti hai.
    final minVal = rows.fold<double>(0, (a, r) => r.amount < a ? r.amount : a);
    final maxY = maxVal <= 0 ? 1.0 : maxVal;
    final minY = minVal < 0 ? minVal : 0.0;
    final interval = (maxY - minY) / 4;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _chartCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1D23),
                  ),
                ),
              ),
              Text(
                'PKR ${_pkrShort(total)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2E7D32),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (rows.isEmpty)
            const SizedBox(
              height: 160,
              child: Center(
                child: Text(
                  'No branches',
                  style: TextStyle(color: _axisLabel),
                ),
              ),
            )
          else
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  minY: minY,
                  maxY: maxY,
                  alignment: BarChartAlignment.spaceAround,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: interval,
                    getDrawingHorizontalLine: (_) =>
                        const FlLine(color: Color(0xFFEEEEEE), strokeWidth: 0.8),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: const Border(
                      left: BorderSide(color: _axis),
                      bottom: BorderSide(color: _axis),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        interval: interval,
                        getTitlesWidget: (value, meta) => Text(
                          _pkrShort(value),
                          style: const TextStyle(
                            fontSize: 9,
                            color: _axisLabel,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final i = value.round();
                          if (i < 0 || i >= rows.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              rows[i].branchName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF6B7280),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => const Color(0xFF1F2333),
                      tooltipRoundedRadius: 8,
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final r = rows[group.x];
                        return BarTooltipItem(
                          '${r.branchName}\nPKR ${r.amount.toStringAsFixed(0)}'
                          ' · ${r.invoiceCount} inv',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        );
                      },
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < rows.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: rows[i].amount,
                            color: rows[i].amount < 0
                                ? const Color(0xFFC62828)
                                : null,
                            gradient: rows[i].amount < 0
                                ? null
                                : const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [_barTop, _barBottom],
                                  ),
                            width: 22,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TopArticleCard extends StatelessWidget {
  final TopArticle? article;
  final String title;
  const _TopArticleCard({required this.article, required this.title});

  @override
  Widget build(BuildContext context) {
    final a = article;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _chartCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1A1D23),
            ),
          ),
          const SizedBox(height: 14),
          if (a == null)
            const Text(
              'No sales yet',
              style: TextStyle(color: Color(0xFF8A8FA3)),
            )
          else
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF6C00).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: const AppIcon(
                      AppIcons.emojiEventsOutlined,
                      color: Color(0xFFEF6C00),
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    a.articleName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${a.quantity} pairs',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFEF6C00),
                      ),
                    ),
                    Text(
                      'PKR ${a.amount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8A8FA3),
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _StatCardData {
  final String label;
  final String value;
  final String icon;
  final Color color;
  _StatCardData(this.label, this.value, this.icon, this.color);
}

class _StatCard extends StatelessWidget {
  final _StatCardData data;
  const _StatCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: data.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(child: AppIcon(data.icon, color: data.color, size: 20)),
              ),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            data.value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1B1F3B),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.label,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF8A8FA3)),
          ),
        ],
      ),
    );
  }
}

class _TodayByBranch extends StatelessWidget {
  final List<BranchSaleToday> rows;
  final String title;
  const _TodayByBranch({required this.rows, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
            child: Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE7E9F0)),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No sales in this period',
                  style: TextStyle(color: Color(0xFF8A8FA3)),
                ),
              ),
            )
          else
            ...rows.map(
              (r) => Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const AppIcon(
                      AppIcons.storefrontOutlined,
                      size: 18,
                      color: AppColors.lightPrimary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        r.branchName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      '${r.invoiceCount} inv',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8A8FA3),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      'PKR ${r.amount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
