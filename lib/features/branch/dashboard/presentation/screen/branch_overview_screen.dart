import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/widget/error_view.dart';

import '../../../../superadmin/overview/data/admin_charts.dart';
import '../../../../superadmin/overview/presentation/providers/overview_provider.dart';
import '../../../../superadmin/overview/presentation/widgets/admin_dashboard_charts.dart';
import '../../../../superadmin/overview/presentation/widgets/dashboard_panels.dart';
import '../../../shared/current_branch_provider.dart';
import '../../data/model/branch_overview_model.dart';
import '../provider/branch_overview_provider.dart';

/// Branch dashboard — head office wale dashboard jaisa layout, sirf apni
/// branch ka data (profit branch ko nahi dikhaya jata).
class BranchOverviewScreen extends ConsumerStatefulWidget {
  const BranchOverviewScreen({super.key});

  @override
  ConsumerState<BranchOverviewScreen> createState() =>
      _BranchOverviewScreenState();
}

class _BranchOverviewScreenState extends ConsumerState<BranchOverviewScreen> {
  /// Upar ke figures ki custom date range; null = aaj.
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

  void _reload() {
    ref.invalidate(branchOverviewProvider);
    ref.invalidate(adminChartsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final today = DateUtils.dateOnly(DateTime.now());
    final branchId = ref.watch(currentBranchIdProvider);
    final overview = ref.watch(branchOverviewProvider);
    // days = 1 ka matlab aaj; range ho to wahi.
    final period = ref.watch(adminChartsProvider((branchId, 1, range)));
    final error = overview.error ?? period.error;
    final data = overview.asData?.value;
    final charts = period.asData?.value;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await ref.read(branchOverviewProvider.future);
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
                        'Overview of your branch',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF8A8FA3),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _reload,
                  icon: const AppIcon(
                    AppIcons.refresh,
                    size: 18,
                    color: AppColors.lightPrimary,
                  ),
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
            if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 60),
                child: Center(
                  child: ErrorView(error: error, onRetry: _reload),
                ),
              )
            else if (data == null || charts == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: AppLoading(),
              )
            else
              _Content(data: data, charts: charts, range: range),
            if (branchId.isNotEmpty) ...[
              const SizedBox(height: 24),
              AdminDashboardCharts(fixedBranchId: branchId),
            ],
          ],
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  final BranchOverviewData data;

  /// Chuni hui muddat (aaj ya custom range) ka data.
  final AdminCharts charts;
  final DateTimeRange? range;

  const _Content({required this.data, required this.charts, this.range});

  @override
  Widget build(BuildContext context) {
    final r = range;
    final period = r == null
        ? 'Today'
        : '${dashboardDate(r.start)} - ${dashboardDate(r.end)}';
    // Aaj ke sale/expense cash counter se (pehle jaise), range ke analytics se.
    final sale = r == null ? data.todaySale : charts.sum((p) => p.netSale);
    final expense = r == null
        ? data.todayExpense
        : charts.sum((p) => p.cashOut);

    final staff = DashSalesTable(
      rows: [
        for (final s in charts.staff)
          (name: s.name, invoices: s.invoices.round(), amount: s.amount),
      ],
      title: 'Sale by staff',
      period: period,
      nameHeader: 'Staff',
      emptyText: 'No sales yet',
    );
    final first = charts.topSelling.firstOrNull;
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Target din ka hota hai — custom range par nahi dikhate.
        if (r == null) ...[
          _Target(sale: sale, target: data.todayTarget),
          const SizedBox(height: 16),
        ],
        DashTopArticle(
          article: first == null
              ? null
              : (
                  name: first.name,
                  quantity: first.quantity.round(),
                  amount: first.amount,
                ),
          period: period,
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashSummaryStrip(
          items: [
            ('Sale', dashPkr(sale)),
            ('Expense', dashPkr(expense)),
            ('Invoices', '${charts.sum((p) => p.invoices).round()}'),
            ('Salesmen', '${data.totalSalesman}'),
            ('Articles', '${data.totalArticles}'),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) => box.maxWidth < 820
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [staff, const SizedBox(height: 16), side],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: staff),
                    const SizedBox(width: 16),
                    Expanded(child: side),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Aaj ka sale target aur kitna ho gaya.
class _Target extends StatelessWidget {
  final double sale;
  final double target;
  const _Target({required this.sale, required this.target});

  static const _muted = Color(0xFF6B7280);

  @override
  Widget build(BuildContext context) {
    final done = target > 0 && sale >= target;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFDDE0E6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            "Today's target",
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if (target <= 0)
            const Text('Not set', style: TextStyle(fontSize: 13, color: _muted))
          else ...[
            Text(
              dashPkr(target),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (sale / target).clamp(0, 1).toDouble(),
              minHeight: 6,
              borderRadius: BorderRadius.circular(4),
              backgroundColor: const Color(0xFFE7E9F0),
              color: done ? const Color(0xFF22A06B) : const Color(0xFFE56A00),
            ),
            const SizedBox(height: 6),
            Text(
              '${(sale / target * 100).toStringAsFixed(1)}% achieved · '
              '${done ? 'Target completed' : '${dashPkr(target - sale)} remaining'}',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
          ],
        ],
      ),
    );
  }
}
