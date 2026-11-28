import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:safishoe_app/core/widget/dash_charts.dart';
import 'package:safishoe_app/core/widget/error_view.dart';
import '../../data/admin_charts.dart';
import '../providers/overview_provider.dart';

const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Admin dashboard ke shoes-POS graphs: upar Branch + Weekly/Monthly filter,
/// neeche saare graphs (sab branches ya chuni hui branch ka data).
class AdminDashboardCharts extends ConsumerStatefulWidget {
  /// Set ho to graphs sirf isi branch ke hote hain (Branch Dashboard):
  /// branch picker aur "Branch Wise Sale" card chhup jate hain.
  final String? fixedBranchId;
  const AdminDashboardCharts({super.key, this.fixedBranchId});

  @override
  ConsumerState<AdminDashboardCharts> createState() =>
      _AdminDashboardChartsState();
}

class _AdminDashboardChartsState extends ConsumerState<AdminDashboardCharts> {
  String? _branchId; // null = All Branches

  @override
  void initState() {
    super.initState();
    _branchId = widget.fixedBranchId;
  }
  int _days = 7; // 7 = Weekly, 30 = Monthly
  DateTimeRange? _range; // Start/End Date; null = Weekly/Monthly

  /// Abhi jo period dikh raha hai (date fields mein yahi dikhta hai).
  DateTimeRange get _shownRange {
    if (_range != null) return _range!;
    final today = DateUtils.dateOnly(DateTime.now());
    return DateTimeRange(
      start: DateTime(today.year, today.month, today.day - (_days - 1)),
      end: today,
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await pickDashboardRange(
      context,
      current: _shownRange,
      isStart: isStart,
    );
    if (picked != null && mounted) setState(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) {
    final q = (_branchId, _days, _range);
    final async = ref.watch(adminChartsProvider(q));
    // Branch dropdown ke options ek baar mil jayen to unhein hi dikhate rehte
    // hain (filter lagne par bhi list saari branches ki rehti hai).
    final branches = async.asData?.value.branches ?? const <BranchSaleRow>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Filters(
          showBranchPicker: widget.fixedBranchId == null,
          branches: branches,
          branchId: _branchId,
          days: _days,
          onBranch: (v) => setState(() => _branchId = v),
          range: _shownRange,
          isCustomRange: _range != null,
          onDays: (v) => setState(() {
            _days = v;
            _range = null;
          }),
          onPickStart: () => _pickDate(isStart: true),
          onPickEnd: () => _pickDate(isStart: false),
          onRefresh: () => ref.invalidate(adminChartsProvider(q)),
        ),
        const SizedBox(height: 16),
        async.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 60),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 30),
            child: Center(
              child: ErrorView(
                error: e,
                onRetry: () => ref.invalidate(adminChartsProvider(q)),
              ),
            ),
          ),
          data: (d) => _Body(
            data: d,
            range: _range,
            branchId: _branchId,
            showBranchWise: widget.fixedBranchId == null,
            showProfit: widget.fixedBranchId == null,
            onPickBranch: (id) => setState(() => _branchId = id),
          ),
        ),
      ],
    );
  }
}

class _Filters extends StatelessWidget {
  final bool showBranchPicker;
  final List<BranchSaleRow> branches;
  final String? branchId;
  final int days;
  final ValueChanged<String?> onBranch;
  final ValueChanged<int> onDays;
  final DateTimeRange range;
  final bool isCustomRange;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final VoidCallback onRefresh;

  const _Filters({
    required this.showBranchPicker,
    required this.branches,
    required this.branchId,
    required this.days,
    required this.onBranch,
    required this.onDays,
    required this.range,
    required this.isCustomRange,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onRefresh,
  });

  static const _primary = Color(0xFF6C47E8);
  static const _border = Color(0xFFE3E6F0);

  @override
  Widget build(BuildContext context) {
    final sorted = [...branches]..sort((a, b) => a.name.compareTo(b.name));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.insights_rounded, color: _primary, size: 20),
              ),
              const SizedBox(width: 10),
              const Text(
                'Analytics',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1A1D23),
                ),
              ),
            ],
          ),
          // Branch picker
          if (showBranchPicker)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Container(
                height: 42,
                padding: const EdgeInsets.only(left: 12, right: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F8FC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.storefront_outlined, size: 18, color: Color(0xFF6B7280)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          isExpanded: true,
                          value: sorted.any((b) => b.id == branchId) ? branchId : null,
                          borderRadius: BorderRadius.circular(10),
                          icon: const Icon(Icons.keyboard_arrow_down_rounded),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1A1D23),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('All Branches', overflow: TextOverflow.ellipsis),
                            ),
                            for (final b in sorted)
                              DropdownMenuItem(
                                value: b.id,
                                child: Text(b.name, overflow: TextOverflow.ellipsis),
                              ),
                          ],
                          onChanged: onBranch,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          // Weekly / Monthly pill toggle
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
            height: 42,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F2F8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Pill('Weekly', !isCustomRange && days == 7, () => onDays(7)),
                _Pill(
                  'Monthly',
                  !isCustomRange && days == 30,
                  () => onDays(30),
                ),
              ],
            ),
          ),
          ),
          DashboardDateField(
            label: 'Start Date',
            value: range.start,
            highlighted: isCustomRange,
            onTap: onPickStart,
          ),
          DashboardDateField(
            label: 'End Date',
            value: range.end,
            highlighted: isCustomRange,
            onTap: onPickEnd,
          ),
          Tooltip(
            message: 'Refresh',
            child: InkWell(
              onTap: onRefresh,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _border),
                ),
                child: const Icon(Icons.refresh_rounded, size: 20, color: _primary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String dashboardDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';

const _maxRangeDays = 366;

/// Start ya End date chunne ka calendar. Nayi range deta hai; cancel par null.
Future<DateTimeRange?> pickDashboardRange(
  BuildContext context, {
  required DateTimeRange current,
  required bool isStart,
}) async {
  final today = DateUtils.dateOnly(DateTime.now());
  final picked = await showDatePicker(
    context: context,
    helpText: isStart ? 'Start Date' : 'End Date',
    initialDate: isStart ? current.start : current.end,
    firstDate: DateTime(2020),
    lastDate: today,
  );
  if (picked == null) return null;
  var start = isStart ? picked : current.start;
  var end = isStart ? current.end : picked;
  // Ulti range na bane — dusri date chuni hui date par aa jati hai.
  if (start.isAfter(end)) {
    if (isStart) {
      end = start;
    } else {
      start = end;
    }
  }
  // Zyada se zyada ek saal; jo date abhi chuni wo waisi hi rehti hai.
  if (DateUtils.addDaysToDate(start, _maxRangeDays - 1).isBefore(end)) {
    if (isStart) {
      end = DateUtils.addDaysToDate(start, _maxRangeDays - 1);
    } else {
      start = DateUtils.addDaysToDate(end, -(_maxRangeDays - 1));
    }
  }
  return DateTimeRange(start: start, end: end);
}

/// Dashboard ka "Start Date" / "End Date" button.
class DashboardDateField extends StatelessWidget {
  final String label;
  final DateTime value;
  final bool highlighted;
  final VoidCallback onTap;

  const DashboardDateField({
    super.key,
    required this.label,
    required this.value,
    required this.highlighted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: highlighted ? _Filters._primary : _Filters._border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 16,
              color: _Filters._primary,
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    height: 1.2,
                    color: Color(0xFF6B7280),
                  ),
                ),
                Text(
                  dashboardDate(value),
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1D23),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;
  const _Pill(this.text, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: selected ? _Filters._primary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _Filters._primary.withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : const Color(0xFF6B7280),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final AdminCharts data;
  final DateTimeRange? range;
  final String? branchId;
  final bool showBranchWise;
  final bool showProfit;
  final ValueChanged<String?> onPickBranch;

  const _Body({
    required this.showBranchWise,
    required this.showProfit,
    required this.data,
    required this.range,
    required this.branchId,
    required this.onPickBranch,
  });

  static const _green = Color(0xFF3B9A5E);
  static const _greenLight = Color(0xFF8ED4AA);

  @override
  Widget build(BuildContext context) {
    final d = data.daily;
    // Custom range mein tareekh (din/mahina); warna weekday ya din.
    final labels = [
      for (final p in d)
        range != null
            ? '${p.day.day}/${p.day.month}'
            : d.length > 7
            ? '${p.day.day}'
            : _wd[p.day.weekday - 1],
    ];
    // Screen par taqreeban 10 labels, taake ek doosre par na charhein.
    final every = d.length <= 7 ? 1 : (d.length / 10).ceil();
    List<double> col(double Function(DailyPoint) f) => [for (final p in d) f(p)];

    final net = data.sum((p) => p.netSale);
    final profit = data.sum((p) => p.profit);
    final pairs = data.sum((p) => p.pairs);
    final invoices = data.sum((p) => p.invoices);
    final margin = [
      for (final p in d) p.netSale <= 0 ? 0.0 : p.profit / p.netSale * 100,
    ];
    final periodLabel = range != null
        ? '${dashboardDate(range!.start)} - ${dashboardDate(range!.end)}'
        : 'Pichle ${d.length} din';

    final cards = <Widget>[
      if (showBranchWise)
      DashCard(
        title: 'Branch Wise Sale',
        subtitle: '$periodLabel · net sale (tap = sirf us branch ka data)',
        child: DashHBars(
          color: const Color(0xFF2E6DA4),
          rows: [
            for (final b in data.branches.where((b) => b.netSale != 0 || b.invoices > 0))
              DashHBarRow(
                label: b.name,
                value: b.netSale,
                right: 'Rs ${fullNum(b.netSale)}',
                sub: '${b.invoices.round()} inv · ${b.pairs.round()} pairs',
                color: b.id == branchId ? const Color(0xFFE08A00) : null,
                onTap: () => onPickBranch(b.id == branchId ? null : b.id),
              ),
          ],
        ),
      ),
      DashCard(
        title: 'Sales (Net)',
        subtitle: 'Invoices − returns + exchange farq',
        child: DashBarChart(
          labels: labels,
          values: col((p) => p.netSale),
          top: _green,
          bottom: _greenLight,
          labelEvery: every,
        ),
      ),
      if (showProfit)
      DashCard(
        title: 'Profit',
        subtitle: 'Sale − purchase cost',
        child: DashLineChart(
          labels: labels,
          values: col((p) => p.profit),
          color: const Color(0xFF42A5F5),
          labelEvery: every,
        ),
      ),
      if (showProfit)
      DashCard(
        title: 'Profit Margin %',
        child: DashLineChart(
          labels: labels,
          values: margin,
          color: const Color(0xFF2E7D32),
          fmt: (v) => v.toStringAsFixed(0),
          labelEvery: every,
        ),
      ),
      DashCard(
        title: 'Pairs Sold',
        subtitle: 'Kitni jodi bikin',
        child: DashBarChart(
          labels: labels,
          values: col((p) => p.pairs),
          top: AppColors.lightPrimary,
          bottom: const Color(0xFF9DB4F5),
          labelEvery: every,
        ),
      ),
      DashCard(
        title: 'Hourly Sale',
        subtitle: 'Din ke kis ghante mein sab se zyada sale',
        child: DashBarChart(
          labels: [for (var h = 0; h < data.hourly.length; h++) '$h'],
          values: data.hourly,
          top: const Color(0xFF1E88A8),
          bottom: const Color(0xFF7FDDF0),
          labelEvery: 2,
        ),
      ),
      DashCard(
        title: 'Top Selling Articles',
        subtitle: 'Quantity sold',
        child: DashHBars(
          color: const Color(0xFF2F7D6D),
          rows: [
            for (final r in data.topSelling)
              DashHBarRow(
                label: r.name,
                value: r.quantity,
                right: '${r.quantity.round()} pairs',
                sub: 'Rs ${fullNum(r.amount)}',
              ),
          ],
        ),
      ),
      if (showProfit)
      DashCard(
        title: 'Top Profit Articles',
        subtitle: 'Profit earned',
        child: DashHBars(
          color: const Color(0xFF3F8F3F),
          rows: [
            for (final r in data.topProfit)
              DashHBarRow(
                label: r.name,
                value: r.profit,
                right: 'Rs ${fullNum(r.profit)}',
                sub: '${r.quantity.round()} pairs',
              ),
          ],
        ),
      ),
      DashCard(
        title: 'Category Wise Sale',
        subtitle: showProfit ? 'Male / Female / Kids… (profit saath mein)' : 'Male / Female / Kids…',
        child: DashHBars(
          color: const Color(0xFF7B47E0),
          rows: [
            for (final r in data.byCategory)
              DashHBarRow(
                label: r.name,
                value: r.amount,
                right: 'Rs ${fullNum(r.amount)}',
                sub: showProfit ? 'Profit Rs ${fullNum(r.profit)}' : '${r.quantity.round()} pairs',
              ),
          ],
        ),
      ),
      // Brand branch screens par nahi dikhaya jata — sirf head office.
      if (showBranchWise)
      DashCard(
        title: 'Brand Wise Sale',
        child: DashHBars(
          color: const Color(0xFF00897B),
          rows: [
            for (final r in data.byBrand)
              DashHBarRow(
                label: r.name,
                value: r.amount,
                right: 'Rs ${fullNum(r.amount)}',
                sub: showProfit ? 'Profit Rs ${fullNum(r.profit)}' : '${r.quantity.round()} pairs',
              ),
          ],
        ),
      ),
      DashCard(
        title: 'Size Wise Sale',
        subtitle: 'Kaun si size zyada bik rahi hai (pairs)',
        child: DashHBars(
          color: const Color(0xFFD9822B),
          rows: [
            for (final r in data.bySize)
              DashHBarRow(
                label: 'Size ${r.name}',
                value: r.quantity,
                right: '${r.quantity.round()} pairs',
                sub: 'Rs ${fullNum(r.amount)}',
              ),
          ],
        ),
      ),
      DashCard(
        title: 'High Sale, Low Stock',
        subtitle: 'Bika zyada, stock bacha kam (restock karo)',
        child: DashHBars(
          color: const Color(0xFF7A2A2A),
          rows: [
            for (final r in data.highSaleLowStock)
              DashHBarRow(
                label: r.name,
                value: r.quantity,
                right: 'Sold ${r.quantity.round()}',
                sub: r.stock <= 0 ? 'Out of stock' : 'Stock ${r.stock.round()}',
              ),
          ],
        ),
      ),
      DashCard(
        title: 'Dead Stock',
        subtitle: 'Is period mein bilkul nahi bika (paisa phansa)',
        child: DashHBars(
          color: const Color(0xFF6B7A99),
          rows: [
            for (final r in data.deadStock)
              DashHBarRow(
                label: r.name,
                value: r.amount,
                right: 'Rs ${fullNum(r.amount)}',
                sub: 'Stock ${r.stock.round()}',
              ),
          ],
        ),
      ),
      DashCard(
        title: 'Staff Wise Sale',
        subtitle: 'Kis ne kitni sale ki (cashier)',
        child: DashHBars(
          color: const Color(0xFF2B6CA3),
          rows: [
            for (final r in data.staff)
              DashHBarRow(
                label: r.name,
                value: r.amount,
                right: 'Rs ${fullNum(r.amount)}',
                sub: '${r.invoices.round()} invoices',
              ),
          ],
        ),
      ),
      DashCard(
        title: 'Top Customers',
        subtitle: 'Sab se zyada khareeda',
        child: DashHBars(
          color: const Color(0xFF2F7D6D),
          rows: [
            for (final r in data.customers)
              DashHBarRow(
                label: r.name,
                value: r.amount,
                right: 'Rs ${fullNum(r.amount)}',
                sub: '${r.invoices.round()} invoices',
              ),
          ],
        ),
      ),
      DashCard(
        title: 'Returns Trend',
        subtitle: 'Wapas hui sale ki rakam',
        child: DashBarChart(
          labels: labels,
          values: col((p) => p.returnAmount),
          top: const Color(0xFFC2185B),
          bottom: const Color(0xFFF48FB1),
          labelEvery: every,
        ),
      ),
      DashCard(
        title: 'Exchanges vs Claims',
        subtitle: 'Exchange aur warranty claims ki ginti',
        child: DashDualBarChart(
          labels: labels,
          a: col((p) => p.exchanges),
          b: col((p) => p.claims),
          colorA: const Color(0xFFE08A00),
          colorB: const Color(0xFFC62828),
          labelA: 'Exchanges',
          labelB: 'Claims',
          fmt: (v) => v.round().toString(),
          labelEvery: every,
        ),
      ),
      DashCard(
        title: 'Discount Trend',
        child: DashBarChart(
          labels: labels,
          values: col((p) => p.discount),
          top: const Color(0xFFB8741A),
          bottom: const Color(0xFFF6CF6A),
          labelEvery: every,
        ),
      ),
      DashCard(
        title: 'Buy 1 Get 1 — Free Pairs',
        subtitle: 'Offer mein di gayi free jodiyan',
        child: DashBarChart(
          labels: labels,
          values: col((p) => p.b1g1Pairs),
          top: const Color(0xFF7B47E0),
          bottom: const Color(0xFFC9B3F5),
          fmt: (v) => v.round().toString(),
          labelEvery: every,
        ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (ctx, c) {
            final cols = c.maxWidth > 1100 ? 4 : (c.maxWidth > 560 ? 2 : 1);
            const gap = 14.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            Widget kpi(String t, String v, Color col) => SizedBox(
              width: w,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border(left: BorderSide(color: col, width: 4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t, style: const TextStyle(fontSize: 12, color: Color(0xFF8A8FA3))),
                    const SizedBox(height: 4),
                    Text(v, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: col)),
                  ],
                ),
              ),
            );
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                kpi('Net Sale', 'Rs ${fullNum(net)}', const Color(0xFF2E7D32)),
                if (showProfit)
                  kpi('Profit', 'Rs ${fullNum(profit)}', const Color(0xFF1E88E5)),
                kpi('Pairs Sold', fullNum(pairs), AppColors.lightPrimary),
                kpi('Invoices', fullNum(invoices), const Color(0xFFE08A00)),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (ctx, c) {
            final cols = c.maxWidth > 900 ? 2 : 1;
            const gap = 16.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [for (final card in cards) SizedBox(width: w, child: card)],
            );
          },
        ),
      ],
    );
  }
}
