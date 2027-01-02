import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_dropdown_style.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:safishoe_app/core/widget/dash_charts.dart' show fullNum;
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:safishoe_app/features/branch/shared/current_branch_provider.dart';

import '../../../branch_counters/presentation/branch_counter_providers.dart';
import '../providers/branch_report_provider.dart';

/// Dashboard graphs ki detail reports — server-side pagination (100 rows per
/// page), scroll karne par agla page server se load hota hai.
enum BranchGraphReport {
  dailySale(
    'Daily Sale Report',
    'Sales, pairs, returns, exchanges, claims, discount and cash — day by day',
    ['daily'],
  ),
  hourlySale('Hourly Sale Report', 'Sale by hour of the day', ['hourly']),
  topArticles('Top Selling Articles', 'Best selling articles by pairs sold', [
    'top_selling',
  ]),
  category('Category Wise Sale', 'Sale by category (Male / Female / Kids…)', [
    'by_category',
  ]),
  brand('Brand Wise Sale', 'Sale by brand', ['by_brand']),
  size('Size Wise Sale', 'Which sizes sell the most', ['by_size']),
  stockAlert(
    'Stock Alert Report',
    'Fast selling articles with low stock, and dead stock',
    ['high_sale_low_stock', 'dead_stock'],
  ),
  staff('Staff Wise Sale', 'Sale by cashier', ['staff_wise']),
  customers('Top Customers', 'Customers with the highest purchases', [
    'top_customers',
  ]);

  final String title;
  final String subtitle;

  /// Server-side report kinds (RPC `branch_report_page`) — har kind ka apna
  /// paginated table.
  final List<String> kinds;
  const BranchGraphReport(this.title, this.subtitle, this.kinds);
}

const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _mo = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _primary = Color(0xFF6C47E8);
const _border = Color(0xFFE3E6F0);
const _ink = Color(0xFF1A1D23);
const _muted = Color(0xFF8A8FA3);

String _date(DateTime d) => '${d.day} ${_mo[d.month - 1]} ${d.year}';
String _rs(double v) => 'Rs ${fullNum(v)}';
String _pct(double part, double total) =>
    total <= 0 ? '0%' : '${(part / total * 100).toStringAsFixed(1)}%';
String _hh(int h) {
  final x = h % 24;
  final v = x % 12 == 0 ? 12 : x % 12;
  return '$v ${x < 12 ? 'AM' : 'PM'}';
}

double _n(Map<String, dynamic> r, String k) => (r[k] as num? ?? 0).toDouble();

class _Kpi {
  final String label, value;
  final Color color;
  const _Kpi(this.label, this.value, this.color);
}

class _Section {
  final String title;
  final List<String> columns;
  final List<List<String>> rows;
  final List<String>? footer;
  final Set<int> textCols;
  const _Section({
    required this.title,
    required this.columns,
    required this.rows,
    required this.textCols,
    this.footer,
  });
}

class BranchGraphReportScreen extends ConsumerStatefulWidget {
  final BranchGraphReport report;
  const BranchGraphReportScreen({super.key, required this.report});

  @override
  ConsumerState<BranchGraphReportScreen> createState() =>
      _BranchGraphReportScreenState();
}

class _BranchGraphReportScreenState
    extends ConsumerState<BranchGraphReportScreen> {
  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  // Default: is mahine ki 1 tarikh se aaj tak.
  late DateTime _start = DateTime(_today().year, _today().month, 1);
  late DateTime _end = _today();

  String _search = '';
  int? _weekday; // sirf Daily Sale Report: 1 = Mon … 7 = Sun
  final _searchCtrl = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // Khali branch = "sab branches" sirf superadmin ke liye; baqi roles ko
  // branch na mile to koi data nahi (nil uuid kisi branch se match nahi karti).
  String get _branchId {
    final id = ref.read(currentBranchIdProvider);
    if (id.isNotEmpty) return id;
    final user = ref.read(authProvider).user;
    return (user?.isSuperAdmin ?? false)
        ? ''
        : '00000000-0000-0000-0000-000000000000';
  }

  ReportPageQuery _query(String kind) => (
    _branchId,
    kind,
    _start,
    _end,
    _search,
    kind == 'daily' ? _weekday : null,
    // Counter par assign manager ko sirf apne counter ka data.
    ref.read(myCounterIdProvider),
  );

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
      for (final k in widget.report.kinds) {
        ref.read(reportPageProvider(_query(k)).notifier).loadMore();
      }
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final init = isStart ? _start : _end;
    final picked = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(2020),
      lastDate: _today().add(const Duration(days: 1)),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked;
        if (_start.isAfter(_end)) _start = _end;
      }
    });
  }

  void _onSearch(String v) {
    // Har keystroke par server call na ho — thori der ruk kar.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() => _search = v.trim());
    });
  }

  String get _searchHint => switch (widget.report) {
    BranchGraphReport.hourlySale => 'Search hour (e.g. 9 AM)',
    BranchGraphReport.topArticles ||
    BranchGraphReport.stockAlert => 'Search article…',
    BranchGraphReport.category => 'Search category…',
    BranchGraphReport.brand => 'Search brand…',
    BranchGraphReport.size => 'Search size…',
    BranchGraphReport.staff => 'Search staff…',
    BranchGraphReport.customers => 'Search customer…',
    BranchGraphReport.dailySale => '',
  };

  void _refresh() {
    for (final k in widget.report.kinds) {
      ref.invalidate(reportPageProvider(_query(k)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final kinds = widget.report.kinds;
    final states = {
      for (final k in kinds) k: ref.watch(reportPageProvider(_query(k))),
    };
    final loading = states.values.any((s) => s.isLoading && s.rows.isEmpty);
    final error = states.values
        .map((s) => s.error)
        .whereType<String>()
        .firstOrNull;
    final loadingMore = states.values.any((s) => s.isLoadingMore);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: SingleChildScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.report.title,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.report.subtitle,
                        style: const TextStyle(fontSize: 13, color: _muted),
                      ),
                    ],
                  ),
                  _DateField(
                    label: 'Start date',
                    value: _start,
                    onTap: () => _pickDate(isStart: true),
                  ),
                  _DateField(
                    label: 'End date',
                    value: _end,
                    onTap: () => _pickDate(isStart: false),
                  ),
                  if (widget.report == BranchGraphReport.dailySale)
                    _FilterBox(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int?>(
                          icon: appDropdownIcon,
                          borderRadius: BorderRadius.circular(10),
                          focusColor: Colors.transparent,
                          value: _weekday,
                          hint: const Text('All days'),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('All days'),
                            ),
                            for (var i = 0; i < 7; i++)
                              DropdownMenuItem<int?>(
                                value: i + 1,
                                child: Text(_wd[i]),
                              ),
                          ],
                          onChanged: (v) => setState(() => _weekday = v),
                        ),
                      ),
                    )
                  else
                    _FilterBox(
                      width: 220,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: _onSearch,
                        decoration: InputDecoration(
                          hintText: _searchHint,
                          hintStyle: const TextStyle(fontSize: 13),
                          border: InputBorder.none,
                          isDense: true,
                          suffixIcon: _searchCtrl.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close, size: 16),
                                  onPressed: () => setState(() {
                                    _debounce?.cancel();
                                    _search = '';
                                    _searchCtrl.clear();
                                  }),
                                ),
                        ),
                      ),
                    ),
                  Tooltip(
                    message: 'Refresh',
                    child: InkWell(
                      onTap: _refresh,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _border),
                        ),
                        child: const Icon(
                          Icons.refresh_rounded,
                          size: 20,
                          color: _primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: AppLoading(),
                )
              else if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 30),
                  child: Center(
                    child: ErrorView(error: error, onRetry: _refresh),
                  ),
                )
              else
                Builder(
                  builder: (_) {
                    final (kpis, sections) = _build(
                      widget.report,
                      states,
                      showPurchase:
                          ref.read(authProvider).user?.isSuperAdmin ?? false,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _KpiRow(kpis),
                        const SizedBox(height: 16),
                        for (final s in sections) ...[
                          _TableCard(section: s),
                          const SizedBox(height: 16),
                        ],
                        if (loadingMore)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Report builders ────────────────────────────────────────────────────────
// Rows server se aati hain (sirf loaded pages); totals / counts poore filtered
// data ke hain (server-side), is liye cards aur footer hamesha poore hote hain.

(List<_Kpi>, List<_Section>) _build(
  BranchGraphReport r,
  Map<String, ReportPageState> st, {
  required bool showPurchase,
}) {
  const hash = '#';
  const green = Color(0xFF2E7D32), blue = AppColors.lightPrimary;
  const amber = Color(0xFFE08A00), pink = Color(0xFFC2185B);
  const red = Color(0xFFC62828), teal = Color(0xFF00897B);

  String shown(ReportPageState s) => '${s.rows.length} of ${s.total} rows';

  // Name / pairs / amount / avg / share — category, brand, size, top articles.
  (List<_Kpi>, List<_Section>) salesList(
    String title,
    String what,
    ReportPageState s, {
    String Function(String)? label,
  }) {
    final amount = s.t('amount'), pairs = s.t('quantity');
    return (
      [
        _Kpi(what, '${s.total}', blue),
        _Kpi('Pairs Sold', fullNum(pairs), amber),
        _Kpi('Amount', _rs(amount), green),
      ],
      [
        _Section(
          title: '$title (${shown(s)})',
          columns: [
            hash,
            what.replaceAll(RegExp(r's$'), ''),
            'Pairs Sold',
            'Amount',
            'Avg Price / Pair',
            'Share',
          ],
          rows: [
            for (var i = 0; i < s.rows.length; i++)
              [
                '${i + 1}',
                label?.call('${s.rows[i]['name']}') ?? '${s.rows[i]['name']}',
                fullNum(_n(s.rows[i], 'quantity')),
                _rs(_n(s.rows[i], 'amount')),
                _rs(
                  _n(s.rows[i], 'quantity') <= 0
                      ? 0
                      : _n(s.rows[i], 'amount') / _n(s.rows[i], 'quantity'),
                ),
                _pct(_n(s.rows[i], 'amount'), amount),
              ],
          ],
          footer: [
            '',
            'Total',
            fullNum(pairs),
            _rs(amount),
            _rs(pairs <= 0 ? 0 : amount / pairs),
            s.total == 0 ? '' : '100%',
          ],
          textCols: const {0, 1},
        ),
      ],
    );
  }

  switch (r) {
    case BranchGraphReport.dailySale:
      final s = st['daily']!;
      final inv = s.t('invoices'), net = s.t('net_sale');
      return (
        [
          _Kpi('Net Sale', _rs(net), green),
          _Kpi('Pairs Sold', fullNum(s.t('pairs')), blue),
          _Kpi('Invoices', fullNum(inv), amber),
          _Kpi('Returns', _rs(s.t('return_amount')), pink),
          _Kpi('Discount', _rs(s.t('discount')), const Color(0xFFB8741A)),
          _Kpi('Exchanges', fullNum(s.t('exchanges')), amber),
          _Kpi('Claims', fullNum(s.t('claims')), red),
          _Kpi('Free Pairs (B1G1)', fullNum(s.t('b1g1_pairs')), _primary),
        ],
        [
          _Section(
            title: 'Day by Day (newest first) — ${shown(s)}',
            columns: const [
              'Date',
              'Day',
              'Invoices',
              'Pairs',
              'Free Pairs (B1G1)',
              'Discount',
              'Return Amt',
              'Returns',
              'Exchanges',
              'Claims',
              'Cash In',
              'Cash Out',
              'Net Sale',
              'Avg / Invoice',
            ],
            rows: [
              for (final p in s.rows)
                () {
                  final day = DateTime.parse('${p['day']}');
                  final i = _n(p, 'invoices');
                  return [
                    _date(day),
                    _wd[day.weekday - 1],
                    fullNum(i),
                    fullNum(_n(p, 'pairs')),
                    fullNum(_n(p, 'b1g1_pairs')),
                    _rs(_n(p, 'discount')),
                    _rs(_n(p, 'return_amount')),
                    fullNum(_n(p, 'returns')),
                    fullNum(_n(p, 'exchanges')),
                    fullNum(_n(p, 'claims')),
                    _rs(_n(p, 'cash_in')),
                    _rs(_n(p, 'cash_out')),
                    _rs(_n(p, 'net_sale')),
                    _rs(i <= 0 ? 0 : _n(p, 'net_sale') / i),
                  ];
                }(),
            ],
            footer: [
              'Total',
              '',
              fullNum(inv),
              fullNum(s.t('pairs')),
              fullNum(s.t('b1g1_pairs')),
              _rs(s.t('discount')),
              _rs(s.t('return_amount')),
              fullNum(s.t('returns')),
              fullNum(s.t('exchanges')),
              fullNum(s.t('claims')),
              _rs(s.t('cash_in')),
              _rs(s.t('cash_out')),
              _rs(net),
              _rs(inv <= 0 ? 0 : net / inv),
            ],
            textCols: const {0, 1},
          ),
        ],
      );

    case BranchGraphReport.hourlySale:
      final s = st['hourly']!;
      final total = s.t('amount');
      final hasPeak = s.totals.containsKey('peak_hour');
      final peak = s.t('peak_hour').toInt();
      return (
        [
          _Kpi('Total Sale', _rs(total), green),
          _Kpi(
            'Peak Hour',
            hasPeak ? '${_hh(peak)} - ${_hh(peak + 1)}' : '—',
            blue,
          ),
          _Kpi(
            'Peak Hour Sale',
            hasPeak ? _rs(s.t('peak_amount')) : '—',
            amber,
          ),
        ],
        [
          _Section(
            title: 'Sale by Hour — ${shown(s)}',
            columns: const ['Hour', 'Sale', 'Share'],
            rows: [
              for (final p in s.rows)
                [
                  '${_hh(_n(p, 'hour').toInt())} - ${_hh(_n(p, 'hour').toInt() + 1)}',
                  _rs(_n(p, 'amount')),
                  _pct(_n(p, 'amount'), total),
                ],
            ],
            footer: ['Total', _rs(total), total <= 0 ? '' : '100%'],
            textCols: const {0},
          ),
        ],
      );

    case BranchGraphReport.topArticles:
      return salesList('Top Selling Articles', 'Articles', st['top_selling']!);

    case BranchGraphReport.category:
      return salesList('Category Wise Sale', 'Categories', st['by_category']!);

    case BranchGraphReport.brand:
      return salesList('Brand Wise Sale', 'Brands', st['by_brand']!);

    case BranchGraphReport.size:
      return salesList(
        'Size Wise Sale',
        'Sizes',
        st['by_size']!,
        label: (n) => 'Size $n',
      );

    case BranchGraphReport.stockAlert:
      final low = st['high_sale_low_stock']!, dead = st['dead_stock']!;
      return (
        [
          _Kpi('Low Stock Articles', '${low.total}', red),
          _Kpi('Dead Stock Articles', '${dead.total}', const Color(0xFF6B7A99)),
          if (showPurchase)
            _Kpi('Dead Stock Value', _rs(dead.t('amount')), amber),
        ],
        [
          _Section(
            title: 'High Sale, Low Stock — restock these (${shown(low)})',
            columns: const [
              hash,
              'Article',
              'Pairs Sold',
              'Stock Left',
              'Status',
            ],
            rows: [
              for (var i = 0; i < low.rows.length; i++)
                [
                  '${i + 1}',
                  '${low.rows[i]['name']}',
                  fullNum(_n(low.rows[i], 'quantity')),
                  fullNum(_n(low.rows[i], 'stock')),
                  _n(low.rows[i], 'stock') <= 0 ? 'Out of stock' : 'Low stock',
                ],
            ],
            textCols: const {0, 1, 4},
          ),
          _Section(
            title: 'Dead Stock — no sale in this period (${shown(dead)})',
            columns: [
              hash,
              'Article',
              'Stock',
              if (showPurchase) 'Stock Value',
            ],
            rows: [
              for (var i = 0; i < dead.rows.length; i++)
                [
                  '${i + 1}',
                  '${dead.rows[i]['name']}',
                  fullNum(_n(dead.rows[i], 'stock')),
                  if (showPurchase) _rs(_n(dead.rows[i], 'amount')),
                ],
            ],
            footer: [
              '',
              'Total',
              fullNum(dead.t('stock')),
              if (showPurchase) _rs(dead.t('amount')),
            ],
            textCols: const {0, 1},
          ),
        ],
      );

    case BranchGraphReport.staff:
    case BranchGraphReport.customers:
      final isStaff = r == BranchGraphReport.staff;
      final s = st[isStaff ? 'staff_wise' : 'top_customers']!;
      final amount = s.t('amount'), inv = s.t('invoices');
      return (
        [
          _Kpi(isStaff ? 'Staff' : 'Customers', '${s.total}', blue),
          _Kpi('Invoices', fullNum(inv), amber),
          _Kpi('Amount', _rs(amount), green),
          _Kpi('Avg / Invoice', _rs(inv <= 0 ? 0 : amount / inv), teal),
        ],
        [
          _Section(
            title:
                '${isStaff ? 'Sale by Staff' : 'Top Customers'} (${shown(s)})',
            columns: [
              hash,
              isStaff ? 'Staff' : 'Customer',
              'Invoices',
              'Amount',
              'Avg / Invoice',
              'Share',
            ],
            rows: [
              for (var i = 0; i < s.rows.length; i++)
                [
                  '${i + 1}',
                  '${s.rows[i]['name']}',
                  fullNum(_n(s.rows[i], 'invoices')),
                  _rs(_n(s.rows[i], 'amount')),
                  _rs(
                    _n(s.rows[i], 'invoices') <= 0
                        ? 0
                        : _n(s.rows[i], 'amount') / _n(s.rows[i], 'invoices'),
                  ),
                  _pct(_n(s.rows[i], 'amount'), amount),
                ],
            ],
            footer: [
              '',
              'Total',
              fullNum(inv),
              _rs(amount),
              _rs(inv <= 0 ? 0 : amount / inv),
              s.total == 0 ? '' : '100%',
            ],
            textCols: const {0, 1},
          ),
        ],
      );
  }
}

// ── Widgets ────────────────────────────────────────────────────────────────

class _KpiRow extends StatelessWidget {
  final List<_Kpi> kpis;
  const _KpiRow(this.kpis);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, c) {
        final cols = c.maxWidth > 1100 ? 4 : (c.maxWidth > 560 ? 2 : 1);
        const gap = 14.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final k in kpis)
              SizedBox(
                width: w,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border(left: BorderSide(color: k.color, width: 4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        k.label,
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        k.value,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: k.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TableCard extends StatelessWidget {
  final _Section section;
  const _TableCard({required this.section});

  @override
  Widget build(BuildContext context) {
    TableRow row(
      List<String> cells, {
      bool header = false,
      bool total = false,
      bool zebra = false,
    }) {
      return TableRow(
        decoration: BoxDecoration(
          color: header
              ? const Color(0xFFF1F2F8)
              : total
              ? const Color(0xFFEDE9FD)
              : zebra
              ? const Color(0xFFFAFAFD)
              : Colors.white,
        ),
        children: [
          for (var i = 0; i < cells.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Text(
                cells[i],
                textAlign: section.textCols.contains(i)
                    ? TextAlign.left
                    : TextAlign.right,
                style: TextStyle(
                  fontSize: header ? 12 : 13,
                  fontWeight: header || total
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: header ? const Color(0xFF4B5160) : _ink,
                ),
              ),
            ),
        ],
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section.title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 12),
          if (section.rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No data', style: TextStyle(color: _muted)),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, c) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: c.maxWidth),
                    child: Table(
                      defaultColumnWidth: const IntrinsicColumnWidth(),
                      border: const TableBorder(
                        horizontalInside: BorderSide(
                          color: _border,
                          width: 0.6,
                        ),
                        bottom: BorderSide(color: _border),
                      ),
                      children: [
                        row(section.columns, header: true),
                        for (var i = 0; i < section.rows.length; i++)
                          row(section.rows[i], zebra: i.isOdd),
                        if (section.footer != null)
                          row(section.footer!, total: true),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  final String label;
  final DateTime value;
  final VoidCallback onTap;
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            suffixIcon: const Icon(
              Icons.calendar_today_outlined,
              size: 16,
              color: _primary,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _border),
            ),
          ),
          child: Text(_date(value), style: const TextStyle(fontSize: 13)),
        ),
      ),
    );
  }
}

class _FilterBox extends StatelessWidget {
  final Widget child;
  final double width;
  const _FilterBox({required this.child, this.width = 140});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border),
      ),
      child: child,
    );
  }
}
