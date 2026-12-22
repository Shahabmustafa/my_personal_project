import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/dash_charts.dart' show fullNum;
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/report_branch_filter_dropdown.dart';

const _primary = Color(0xFF6C47E8);
const _border = Color(0xFFE3E6F0);
const _ink = Color(0xFF1A1D23);
const _muted = Color(0xFF8A8FA3);
const _green = Color(0xFF22A06B);
const _red = Color(0xFFE5484D);
const _blue = AppColors.lightPrimary;
const _mo = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _date(DateTime d) => '${d.day} ${_mo[d.month - 1]} ${d.year}';
String _ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _rs(double v) => 'Rs ${fullNum(v)}';
double _n(Map? m, String k) => ((m?[k]) as num? ?? 0).toDouble();

typedef _Query = ({String? branchId, DateTime from, DateTime to});

/// RPC `profit_loss_report` (profit_loss_report_migration.sql).
final _profitLossProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, _Query>((ref, q) async {
  final res = await Supabase.instance.client.rpc('profit_loss_report', params: {
    'p_branch_id': q.branchId,
    'p_from': _ymd(q.from),
    'p_to': _ymd(q.to),
  });
  return Map<String, dynamic>.from(res as Map);
});

/// Admin ka Profit & Loss — sales, returns, exchanges, discounts, COGS,
/// branch/head-office expenses, salaries, pair incentive aur claim loss,
/// branch-wise breakup ke sath.
class ProfitLossReportScreen extends ConsumerStatefulWidget {
  const ProfitLossReportScreen({super.key});

  @override
  ConsumerState<ProfitLossReportScreen> createState() =>
      _ProfitLossReportScreenState();
}

class _ProfitLossReportScreenState
    extends ConsumerState<ProfitLossReportScreen> {
  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  late DateTime _from = DateTime(_today().year, _today().month, 1);
  late DateTime _to = _today();
  String? _branchId;

  _Query get _q => (branchId: _branchId, from: _from, to: _to);

  Future<void> _pick({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: _today(),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _from = picked;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = picked;
        if (_from.isAfter(_to)) _from = _to;
      }
    });
  }

  void _preset(String p) {
    final t = _today();
    setState(() {
      switch (p) {
        case 'today':
          _from = _to = t;
        case 'month':
          _from = DateTime(t.year, t.month, 1);
          _to = t;
        case 'last':
          _from = DateTime(t.year, t.month - 1, 1);
          _to = DateTime(t.year, t.month, 0);
        case 'year':
          _from = DateTime(t.year, 1, 1);
          _to = t;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_profitLossProvider(_q));
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(_profitLossProvider(_q).future),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(),
              const SizedBox(height: 20),
              async.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: AppLoading(),
                ),
                error: (e, _) => ErrorView(
                  error: friendlyError(e),
                  onRetry: () => ref.invalidate(_profitLossProvider(_q)),
                ),
                data: _body,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Profit & Loss',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            SizedBox(height: 2),
            Text('Sales, cost, expenses, salaries and net profit',
                style: TextStyle(fontSize: 13, color: _muted)),
          ],
        ),
        ReportBranchFilterDropdown(
          value: _branchId,
          onChanged: (v) => setState(() => _branchId = v),
        ),
        _DateField(
            label: 'Start date', value: _from, onTap: () => _pick(isStart: true)),
        _DateField(
            label: 'End date', value: _to, onTap: () => _pick(isStart: false)),
        for (final p in const [
          ('today', 'Today'),
          ('month', 'This Month'),
          ('last', 'Last Month'),
          ('year', 'This Year'),
        ])
          ActionChip(
            label: Text(p.$2, style: const TextStyle(fontSize: 12)),
            backgroundColor: Colors.white,
            side: const BorderSide(color: _border),
            onPressed: () => _preset(p.$1),
          ),
        Tooltip(
          message: 'Refresh',
          child: InkWell(
            onTap: () => ref.invalidate(_profitLossProvider(_q)),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _border),
              ),
              child: const Icon(Icons.refresh_rounded, size: 20, color: _primary),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(Map<String, dynamic> d) {
    final s = Map<String, dynamic>.from(d['summary'] as Map? ?? {});
    final heads = (d['expense_heads'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final branches = (d['branches'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final memo = d['memo'] as Map?;

    final net = _n(s, 'net_sales');
    final profit = _n(s, 'net_profit');
    String pct(double v) =>
        net <= 0 ? '—' : '${(v / net * 100).toStringAsFixed(1)}%';

    final kpis = [
      _Kpi('Net Sales', _rs(net), _blue),
      _Kpi('Gross Profit', _rs(_n(s, 'gross_profit')), _green),
      _Kpi('Total Expenses', _rs(_n(s, 'total_expenses')), Colors.orange),
      _Kpi('Net Profit', _rs(profit), profit >= 0 ? _green : _red,
          sub: 'Margin ${pct(profit)}'),
    ];

    final lines = <_Line>[
      _Line('Gross Sales (before discount)', _n(s, 'gross_sales')),
      _Line('Less: Discounts', -_n(s, 'discounts'), indent: true),
      _Line('Sales (invoiced)', _n(s, 'invoiced'), bold: true),
      _Line('Less: Sale Returns', -_n(s, 'returns'), indent: true),
      _Line('Exchange Difference', _n(s, 'exchange_diff'), indent: true),
      _Line('Net Sales', net, bold: true, top: true),
      _Line('Cost of Goods Sold (purchase cost)', -_n(s, 'cogs'), indent: true),
      _Line('Gross Profit', _n(s, 'gross_profit'),
          bold: true, top: true, color: _green),
      _Line('Branch Expenses', -_n(s, 'branch_expenses'), indent: true),
      _Line('Head Office Expenses', -_n(s, 'ho_expenses'), indent: true),
      _Line('Employee Salaries (incl. commission)', -_n(s, 'salaries'),
          indent: true),
      _Line('Pair Incentive', -_n(s, 'incentives'), indent: true),
      _Line('Claim Loss (approved, at cost)', -_n(s, 'claim_loss'),
          indent: true),
      _Line('Total Expenses', -_n(s, 'total_expenses'), bold: true, top: true),
      _Line('Net Profit / (Loss)', profit,
          bold: true, top: true, color: profit >= 0 ? _green : _red, big: true),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${_date(_from)}  →  ${_date(_to)}',
            style: const TextStyle(fontSize: 12, color: _muted)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [for (final k in kpis) _KpiCard(k)],
        ),
        const SizedBox(height: 20),
        _Card(
          title: 'Profit & Loss Statement',
          subtitle:
              '${fullNum(_n(s, 'invoices'))} invoices · ${fullNum(_n(s, 'pairs'))} pairs · '
              '${fullNum(_n(s, 'return_count'))} returns · ${fullNum(_n(s, 'exchange_count'))} exchanges',
          child: Column(children: [
            for (final l in lines) _LineRow(l, pct: pct(l.amount.abs())),
          ]),
        ),
        const SizedBox(height: 20),
        _Card(
          title: 'Expense Breakdown',
          subtitle: 'Expense heads (branch + head office)',
          child: heads.isEmpty
              ? const _Empty('No expenses in this period')
              : _SimpleTable(
                  headers: const ['Head', 'Type', 'Amount'],
                  rows: [
                    for (final h in heads)
                      [
                        '${h['name']}',
                        '${h['scope']}',
                        _rs(_n(h, 'amount')),
                      ],
                  ],
                  rightAlignFrom: 2,
                ),
        ),
        const SizedBox(height: 20),
        _Card(
          title: 'Branch-wise Profit & Loss',
          subtitle: 'Head-office expenses are not included here',
          child: branches.isEmpty
              ? const _Empty('No activity in this period')
              : _SimpleTable(
                  headers: const [
                    'Branch', 'Invoices', 'Net Sales', 'COGS', 'Gross Profit',
                    'Expenses', 'Salaries', 'Incentive', 'Claims', 'Net Profit',
                  ],
                  rows: [
                    for (final b in branches)
                      [
                        '${b['name']}',
                        fullNum(_n(b, 'invoices')),
                        _rs(_n(b, 'net_sales')),
                        _rs(_n(b, 'cogs')),
                        _rs(_n(b, 'gross_profit')),
                        _rs(_n(b, 'expenses')),
                        _rs(_n(b, 'salaries')),
                        _rs(_n(b, 'incentives')),
                        _rs(_n(b, 'claim_loss')),
                        _rs(_n(b, 'net_profit')),
                      ],
                  ],
                  rightAlignFrom: 1,
                  colorLast: [for (final b in branches) _n(b, 'net_profit') >= 0],
                ),
        ),
        const SizedBox(height: 20),
        _Card(
          title: 'Stock & Purchase (for reference)',
          subtitle: 'Not part of profit — inventory side. Purchases are shown for all branches only.',
          child: _SimpleTable(
            headers: const ['Item', 'Amount'],
            rows: [
              ['Purchases (net of discount)', _rs(_n(memo, 'purchases'))],
              ['Purchase Returns', _rs(_n(memo, 'purchase_returns'))],
              [
                'Branch Stock Value (at cost)',
                _rs(_n(memo, 'branch_stock_value'))
              ],
              [
                'Head Office Stock Value (at cost)',
                _rs(_n(memo, 'head_office_stock_value'))
              ],
            ],
            rightAlignFrom: 1,
          ),
        ),
      ],
    );
  }
}

class _Kpi {
  final String label, value;
  final String? sub;
  final Color color;
  const _Kpi(this.label, this.value, this.color, {this.sub});
}

class _KpiCard extends StatelessWidget {
  final _Kpi k;
  const _KpiCard(this.k);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k.label, style: const TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(k.value,
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold, color: k.color)),
          ),
          if (k.sub != null) ...[
            const SizedBox(height: 4),
            Text(k.sub!, style: const TextStyle(fontSize: 11, color: _muted)),
          ],
        ],
      ),
    );
  }
}

class _Line {
  final String label;
  final double amount;
  final bool bold, indent, top, big;
  final Color? color;
  const _Line(this.label, this.amount,
      {this.bold = false,
      this.indent = false,
      this.top = false,
      this.big = false,
      this.color});
}

class _LineRow extends StatelessWidget {
  final _Line l;
  final String pct;
  const _LineRow(this.l, {required this.pct});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: l.big ? 16 : 13.5,
      fontWeight: l.bold ? FontWeight.w700 : FontWeight.w400,
      color: l.color ?? _ink,
    );
    final amt = l.amount < 0 ? '(${_rs(l.amount.abs())})' : _rs(l.amount);
    return Container(
      padding: EdgeInsets.fromLTRB(l.indent ? 20 : 0, 9, 0, 9),
      decoration: BoxDecoration(
        border: Border(
          top: l.top ? const BorderSide(color: _border) : BorderSide.none,
          bottom: const BorderSide(color: Color(0xFFF0F1F6)),
        ),
      ),
      child: Row(
        children: [
          Expanded(child: Text(l.label, style: style)),
          SizedBox(
            width: 60,
            child: Text(l.bold ? pct : '',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 11, color: _muted)),
          ),
          SizedBox(
            width: 150,
            child: Text(amt, textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  const _Card({required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!,
                style: const TextStyle(fontSize: 12, color: _muted)),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
            child: Text(text, style: const TextStyle(color: _muted))),
      );
}

class _SimpleTable extends StatelessWidget {
  final List<String> headers;
  final List<List<String>> rows;
  final int rightAlignFrom;
  final List<bool>? colorLast;
  const _SimpleTable({
    required this.headers,
    required this.rows,
    required this.rightAlignFrom,
    this.colorLast,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(
            minWidth: MediaQuery.of(context).size.width > 700 ? 600 : 0),
        child: DataTable(
          headingRowHeight: 40,
          dataRowMinHeight: 38,
          dataRowMaxHeight: 38,
          columnSpacing: 28,
          columns: [
            for (var i = 0; i < headers.length; i++)
              DataColumn(
                numeric: i >= rightAlignFrom,
                label: Text(headers[i],
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ),
          ],
          rows: [
            for (var r = 0; r < rows.length; r++)
              DataRow(cells: [
                for (var c = 0; c < rows[r].length; c++)
                  DataCell(Text(
                    rows[r][c],
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: c == rows[r].length - 1 && colorLast != null
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: c == rows[r].length - 1 && colorLast != null
                          ? (colorLast![r] ? _green : _red)
                          : _ink,
                    ),
                  )),
              ]),
          ],
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  final String label;
  final DateTime value;
  final VoidCallback onTap;
  const _DateField(
      {required this.label, required this.value, required this.onTap});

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
            suffixIcon: const Icon(Icons.calendar_today_outlined,
                size: 16, color: _primary),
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
