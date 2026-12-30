import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../branch/shared/current_branch_provider.dart';
import '../../../../branch/branch_counters/presentation/branch_counter_providers.dart'
    show myCounterIdProvider;
import 'report_branch_filter_dropdown.dart';
import 'report_side_panel.dart';
import 'report_summary_card.dart';
import 'report_table_shell.dart';

import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/core/widget/cash_counter_bar_chart.dart';
export 'package:safishoe_app/core/widget/cash_counter_bar_chart.dart' show CashCounterBar;

/// Report ke upar ka ek summary card.
class SimpleReportCard {
  final String label;
  final String value;
  final String icon;
  final Color color;
  const SimpleReportCard(this.label, this.value, this.icon, this.color);
}

/// Row click par khulne wali detail — upar label/value fields, neeche
/// (zaroorat ho to) ek table.
class SimpleDetail {
  final String title;

  /// Title ke neeche choti line (jaise branch · counter).
  final String? subtitle;

  /// Upar bade number wale tiles.
  final List<SimpleDetailStat> highlights;

  /// Ho to bar graph (har bar ki amount bhi neeche list hoti hai).
  final List<CashCounterBar> chart;
  final List<(String, String)> fields;
  final String tableTitle;
  final List<String> tableColumns;
  final List<List<String>> tableRows;
  const SimpleDetail({
    required this.title,
    this.subtitle,
    this.highlights = const [],
    this.chart = const [],
    this.fields = const [],
    this.tableTitle = 'Details',
    this.tableColumns = const [],
    this.tableRows = const [],
  });
}

class SimpleDetailStat {
  final String label;
  final String value;
  final Color color;
  const SimpleDetailStat(this.label, this.value, this.color);
}

class SimpleReportRow {
  final List<String> cells;

  /// Row click par detail laane wala — null ho to row click nahi hoti.
  final Future<SimpleDetail> Function()? detail;
  const SimpleReportRow(this.cells, {this.detail});
}

class SimpleReportData {
  final List<SimpleReportCard> cards;
  final List<String> columns;

  /// Jin columns ke numbers right-align hon (index).
  final Set<int> numericColumns;
  final List<SimpleReportRow> rows;
  const SimpleReportData({
    required this.cards,
    required this.columns,
    required this.rows,
    this.numericColumns = const {},
  });
}

/// Report chalane ke liye filter — [from]/[to] Pakistan ke din (dono shamil),
/// [branchId] null = sab branches.
class SimpleReportQuery {
  final DateTime from;
  final DateTime to;
  final String? branchId;

  /// Manager ka apna counter — null = poori branch.
  final String? counterId;

  /// Branch user ko purchase price/value nahi dikhani.
  final bool hidePurchase;
  const SimpleReportQuery(this.from, this.to, this.branchId,
      [this.counterId, this.hidePurchase = false]);

  /// Pakistan (UTC+5) din ki hadd — created_at jaise timestamptz columns ke
  /// liye: [start, endExclusive).
  String get startIso =>
      DateTime.utc(from.year, from.month, from.day)
          .subtract(const Duration(hours: 5))
          .toIso8601String();
  String get endIso =>
      DateTime.utc(to.year, to.month, to.day + 1)
          .subtract(const Duration(hours: 5))
          .toIso8601String();
}

String rs(num v) {
  final neg = v < 0;
  final s = v.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${neg ? '-' : ''}Rs. $b';
}

String fmtDate(DateTime d) {
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
}

String fmtDateTime(DateTime d) {
  final l = d.toLocal();
  final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
  return '${fmtDate(l)} $h:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'AM' : 'PM'}';
}

/// Config se chalne wali report screen: filters (date / branch), cards,
/// search, table (pagination), row click par detail.
class SimpleReportScreen extends ConsumerStatefulWidget {
  final String title;

  /// Branch user: sirf apni branch (branch filter nahi).
  final bool restrictToOwnBranch;
  final bool showDates;

  /// true ho to default range sirf aaj ka din (warna is mahine ka).
  final bool defaultToday;
  final String searchHint;
  final Future<SimpleReportData> Function(SimpleReportQuery q) fetch;

  const SimpleReportScreen({
    super.key,
    required this.title,
    required this.fetch,
    this.restrictToOwnBranch = false,
    this.showDates = true,
    this.defaultToday = false,
    this.searchHint = 'Search…',
  });

  @override
  ConsumerState<SimpleReportScreen> createState() => _SimpleReportScreenState();
}

enum _Period { today, month, year, custom }

class _SimpleReportScreenState extends ConsumerState<SimpleReportScreen> {
  static const _grey = Color(0xFF8A8FA3);
  static const _pageSize = 50;
  static const _mon = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  _Period get _defaultPeriod =>
      widget.defaultToday ? _Period.today : _Period.month;

  late _Period _period = _defaultPeriod;
  late DateTime _from;
  late DateTime _to;
  String? _branchId; // admin ka filter
  String _search = '';
  int _page = 0;

  SimpleReportData? _data;
  Object? _error;
  bool _loading = true;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _applyPeriod(_defaultPeriod, load: false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  static DateTime _today() {
    final t = DateTime.now().toUtc().add(const Duration(hours: 5));
    return DateTime(t.year, t.month, t.day);
  }

  void _applyPeriod(_Period p, {bool load = true}) {
    final t = _today();
    switch (p) {
      case _Period.today:
        _from = t;
        _to = t;
      case _Period.month:
        _from = DateTime(t.year, t.month, 1);
        _to = t;
      case _Period.year:
        _from = DateTime(t.year, 1, 1);
        _to = t;
      case _Period.custom:
        break;
    }
    _period = p;
    if (load) _load();
  }

  Future<void> _openFilter() async {
    final r = await showDialog<(_Period, DateTime, DateTime)>(
      context: context,
      builder: (_) =>
          _PeriodFilterDialog(period: _period, from: _from, to: _to),
    );
    if (r == null) return;
    setState(() {
      _period = r.$1;
      _from = r.$2;
      _to = r.$3.isBefore(r.$2) ? r.$2 : r.$3;
    });
    _load();
  }

  String? get _effectiveBranch => widget.restrictToOwnBranch
      ? ref.read(currentBranchIdProvider)
      : _branchId;

  String? get _effectiveCounter =>
      widget.restrictToOwnBranch ? ref.read(myCounterIdProvider) : null;

  Future<void> _load() async {
    final token = ++_token;
    setState(() {
      _loading = true;
      _error = null;
      _page = 0;
    });
    try {
      final data = await widget.fetch(
          SimpleReportQuery(_from, _to, _effectiveBranch, _effectiveCounter,
              widget.restrictToOwnBranch));
      if (!mounted || token != _token) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  List<SimpleReportRow> get _filtered {
    final rows = _data?.rows ?? const <SimpleReportRow>[];
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return rows;
    return rows
        .where((r) => r.cells.any((c) => c.toLowerCase().contains(q)))
        .toList();
  }

  String get _rangeLabel {
    String d(DateTime x) => '${x.day} ${_mon[x.month - 1]} ${x.year}';
    return _from == _to ? d(_from) : '${d(_from)} – ${d(_to)}';
  }

  /// Sale Summary jaisa header: title, date range (X = This Month par wapas),
  /// branch, Filter, refresh.
  Widget _header(bool isMobile) {
    final title = Text(widget.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold));
    final range = TextButton.icon(
      onPressed: _period == _defaultPeriod
          ? null
          : () {
              setState(() => _applyPeriod(_defaultPeriod, load: false));
              _load();
            },
      icon: _period == _defaultPeriod
          ? const AppIcon(AppIcons.calendarTodayOutlined, size: 16)
          : const AppIcon(AppIcons.clear, size: 16),
      label: Text(_rangeLabel),
    );
    final branch = ReportBranchFilterDropdown(
      value: _branchId,
      onChanged: (v) {
        setState(() => _branchId = v);
        _load();
      },
    );
    final filter = OutlinedButton.icon(
      icon: const AppIcon(AppIcons.filterAltOutlined, size: 18),
      label: const Text('Filter'),
      onPressed: _openFilter,
    );
    final refresh = IconButton(
      icon: const AppIcon(AppIcons.refresh, size: 18),
      onPressed: _load,
    );
    final showBranch = !widget.restrictToOwnBranch;

    if (isMobile) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: title), refresh]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (widget.showDates) range,
          if (showBranch) branch,
          if (widget.showDates) filter,
        ]),
      ]);
    }
    return Row(children: [
      Expanded(child: title),
      if (widget.showDates) ...[range, const SizedBox(width: 8)],
      if (showBranch) ...[branch, const SizedBox(width: 8)],
      if (widget.showDates) ...[filter, const SizedBox(width: 8)],
      refresh,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    // Counters der se load hon to manager ka counter baad mein bhi lag jaye.
    if (widget.restrictToOwnBranch) {
      ref.listen(myCounterIdProvider, (prev, next) {
        if (prev != next) _load();
      });
    }
    final isMobile = Responsive(context).isMobile;
    final data = _data;
    final filtered = _filtered;
    final pages = (filtered.length / _pageSize).ceil().clamp(1, 1 << 30);
    final page = _page.clamp(0, pages - 1);
    final shown = filtered.skip(page * _pageSize).take(_pageSize).toList();

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _header(isMobile),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 240,
              child: TextField(cursorHeight: 16, 
                decoration: InputDecoration(
                  isDense: true,
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onChanged: (v) => setState(() {
                  _search = v;
                  _page = 0;
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (data != null && data.cards.isNotEmpty)
          isMobile
              ? Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final c in data.cards)
                    SizedBox(
                        width: (MediaQuery.of(context).size.width - 50) / 2,
                        child: _card(c)),
                ])
              : Row(children: [
                  for (var i = 0; i < data.cards.length; i++) ...[
                    if (i > 0) const SizedBox(width: 14),
                    Expanded(child: _card(data.cards[i])),
                  ],
                ]),
        const SizedBox(height: 14),
        Expanded(
          child: _loading && data == null
              ? const AppLoading()
              : _error != null
                  ? Center(
                      child: ErrorView(error: _error, onRetry: _load))
                  : data == null || filtered.isEmpty
                      ? const Center(
                          child: Text('No records found',
                              style: TextStyle(color: _grey)))
                      : Column(children: [
                          Expanded(
                            child: Stack(children: [
                              SingleChildScrollView(
                                child: ReportTableShell(
                                  columns: [
                                    for (var i = 0; i < data.columns.length; i++)
                                      DataColumn(
                                        label: Text(data.columns[i]),
                                        numeric: data.numericColumns.contains(i),
                                      ),
                                  ],
                                  rows: [
                                    for (final r in shown)
                                      DataRow(
                                        onSelectChanged: r.detail == null
                                            ? null
                                            : (_) => _openDetail(r),
                                        cells: [
                                          for (final c in r.cells)
                                            DataCell(Text(c)),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                              if (_loading)
                                const Positioned(
                                    top: 0,
                                    left: 0,
                                    right: 0,
                                    child: LinearProgressIndicator()),
                            ]),
                          ),
                          const SizedBox(height: 8),
                          Row(children: [
                            Text('${filtered.length} records',
                                style: const TextStyle(color: _grey)),
                            const Spacer(),
                            IconButton(
                              icon: const Icon(Icons.chevron_left),
                              onPressed: page > 0
                                  ? () => setState(() => _page = page - 1)
                                  : null,
                            ),
                            Text('${page + 1} / $pages'),
                            IconButton(
                              icon: const Icon(Icons.chevron_right),
                              onPressed: page < pages - 1
                                  ? () => setState(() => _page = page + 1)
                                  : null,
                            ),
                          ]),
                        ]),
        ),
      ]),
    );
  }

  Widget _card(SimpleReportCard c) => ReportSummaryCard(
      label: c.label, value: c.value, icon: c.icon, color: c.color);

  Future<void> _openDetail(SimpleReportRow r) async {
    await showReportSidePanel(
      context,
      builder: (_) => _DetailPanel(load: r.detail!),
    );
  }
}

class _DetailPanel extends StatefulWidget {
  final Future<SimpleDetail> Function() load;
  const _DetailPanel({required this.load});

  @override
  State<_DetailPanel> createState() => _DetailPanelState();
}

class _DetailPanelState extends State<_DetailPanel> {
  late final Future<SimpleDetail> _future = widget.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SimpleDetail>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const AppLoading();
            }
            if (snap.hasError) {
              return Column(children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                Expanded(child: Center(child: ErrorView(error: snap.error))),
              ]);
            }
            return _DetailBody(d: snap.data!);
          },
        );
  }
}

/// Filter dialog: Today / This Month / This Year jaldi chunne ke liye, aur
/// Start / End date fields (khud date chuno to period "Custom" ho jata hai).
/// Apply par (period, from, to) wapas.
class _PeriodFilterDialog extends StatefulWidget {
  final _Period period;
  final DateTime from;
  final DateTime to;
  const _PeriodFilterDialog(
      {required this.period, required this.from, required this.to});

  @override
  State<_PeriodFilterDialog> createState() => _PeriodFilterDialogState();
}

class _PeriodFilterDialogState extends State<_PeriodFilterDialog> {
  late _Period _period = widget.period;
  late DateTime _from = widget.from;
  late DateTime _to = widget.to;

  static DateTime _today() {
    final t = DateTime.now().toUtc().add(const Duration(hours: 5));
    return DateTime(t.year, t.month, t.day);
  }

  void _preset(_Period p) {
    final t = _today();
    setState(() {
      _period = p;
      _to = t;
      _from = switch (p) {
        _Period.today => t,
        _Period.month => DateTime(t.year, t.month, 1),
        _Period.year => DateTime(t.year, 1, 1),
        _Period.custom => _from,
      };
    });
  }

  Future<void> _pick({required bool start}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _from : _to,
      firstDate: start ? DateTime(2020) : _from,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _period = _Period.custom;
      if (start) {
        _from = picked;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = picked;
      }
    });
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Widget _dateField(String label, DateTime value, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            isDense: true,
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            suffixIcon: const Padding(
              padding: EdgeInsets.all(12),
              child: AppIcon(AppIcons.calendarTodayOutlined, size: 18),
            ),
          ),
          child: Text(_fmt(value), style: const TextStyle(fontSize: 14)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: const Row(children: [
        AppIcon(AppIcons.filterAltOutlined, size: 20),
        SizedBox(width: 8),
        Text('Filter',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ]),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<_Period>(
              showSelectedIcon: false,
              emptySelectionAllowed: true,
              segments: const [
                ButtonSegment(value: _Period.today, label: Text('Today')),
                ButtonSegment(value: _Period.month, label: Text('This Month')),
                ButtonSegment(value: _Period.year, label: Text('This Year')),
              ],
              selected:
                  _period == _Period.custom ? const {} : {_period},
              onSelectionChanged: (s) {
                if (s.isNotEmpty) _preset(s.first);
              },
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                  child: _dateField(
                      'Start Date', _from, () => _pick(start: true))),
              const SizedBox(width: 12),
              Expanded(
                  child:
                      _dateField('End Date', _to, () => _pick(start: false))),
            ]),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (_period, _from, _to)),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

// ── Detail panel layout ──────────────────────────────────────────────────

const _dLine = Color(0xFFE7E9F0);
const _dMuted = Color(0xFF8A8FA3);

class _DetailBody extends StatelessWidget {
  final SimpleDetail d;
  const _DetailBody({required this.d});

  Widget _section(String title, Widget child) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _dLine),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          child,
        ]),
      );

  Widget _stat(SimpleDetailStat st) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _dLine),
        ),
        child: Row(children: [
          Container(
            width: 4,
            height: 36,
            decoration: BoxDecoration(
              color: st.color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(st.label,
                      style: const TextStyle(fontSize: 12, color: _dMuted)),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(st.value,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: st.color)),
                  ),
                ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Header
      Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: _dLine)),
        ),
        child: Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              if (d.subtitle != null) ...[
                const SizedBox(height: 4),
                Text(d.subtitle!,
                    style: const TextStyle(fontSize: 13, color: _dMuted)),
              ],
            ]),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
        ]),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (d.highlights.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: LayoutBuilder(builder: (context, c) {
                    final cols = c.maxWidth < 420 ? 1 : 2;
                    final w = (c.maxWidth - (cols - 1) * 12) / cols;
                    return Wrap(spacing: 12, runSpacing: 12, children: [
                      for (final h in d.highlights)
                        SizedBox(width: w, child: _stat(h)),
                    ]);
                  }),
                ),
              if (d.chart.isNotEmpty)
                _section('Breakdown', CashCounterBarChart(bars: d.chart)),
              if (d.fields.isNotEmpty)
                _section(
                  'Details',
                  Column(children: [
                    for (var i = 0; i < d.fields.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: i == d.fields.length - 1
                              ? null
                              : const Border(
                                  bottom: BorderSide(color: _dLine)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(d.fields[i].$1,
                                  style: const TextStyle(
                                      fontSize: 13, color: _dMuted)),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(d.fields[i].$2,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ),
                  ]),
                ),
              if (d.tableRows.isNotEmpty)
                _section(
                  d.tableTitle,
                  ReportTableShell(
                    columns: [
                      for (final c in d.tableColumns)
                        DataColumn(label: Text(c)),
                    ],
                    rows: [
                      for (final r in d.tableRows)
                        DataRow(cells: [
                          for (final c in r) DataCell(Text(c)),
                        ]),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ]);
  }
}
