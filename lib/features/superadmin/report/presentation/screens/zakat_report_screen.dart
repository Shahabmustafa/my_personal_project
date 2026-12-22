import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/dash_charts.dart' show fullNum;
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _primary = Color(0xFF6C47E8);
const _border = Color(0xFFE3E6F0);
const _ink = Color(0xFF1A1D23);
const _muted = Color(0xFF8A8FA3);
const _green = Color(0xFF22A06B);
const _red = Color(0xFFE5484D);

/// Silver nisab = 52.5 tola.
const _silverNisabTola = 52.5;
const _zakatRate = 0.025;

String _rs(double v) => 'Rs ${fullNum(v)}';
double _n(Map? m, String k) => ((m?[k]) as num? ?? 0).toDouble();

/// RPC `zakat_report` (zakat_report_migration.sql). Family key = stock basis.
final _zakatProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, basis) async {
  final res = await Supabase.instance.client
      .rpc('zakat_report', params: {'p_stock_basis': basis});
  return Map<String, dynamic>.from(res as Map);
});

/// Admin ka Zakat report — cash, bank, stock, receivables minus payables,
/// nisab check aur 2.5% zakat.
class ZakatReportScreen extends ConsumerStatefulWidget {
  const ZakatReportScreen({super.key});

  @override
  ConsumerState<ZakatReportScreen> createState() => _ZakatReportScreenState();
}

class _ZakatReportScreenState extends ConsumerState<ZakatReportScreen> {
  // Stock hamesha purchase price par value hota hai.
  static const String _basis = 'purchase';
  final _silverCtrl = TextEditingController();
  final _otherAssetsCtrl = TextEditingController();
  final _otherLiabCtrl = TextEditingController();

  @override
  void dispose() {
    _silverCtrl.dispose();
    _otherAssetsCtrl.dispose();
    _otherLiabCtrl.dispose();
    super.dispose();
  }

  double _val(TextEditingController c) =>
      double.tryParse(c.text.replaceAll(',', '').trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_zakatProvider(_basis));
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(_zakatProvider(_basis).future),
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
                  onRetry: () => ref.invalidate(_zakatProvider(_basis)),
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
    InputDecoration deco(String label, String hint) => InputDecoration(
          labelText: label,
          hintText: hint,
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _border),
          ),
        );
    final fmt = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

    return Wrap(
      spacing: 16,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Zakat Report',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            SizedBox(height: 2),
            Text('Cash, bank, stock and receivables less payables — 2.5%',
                style: TextStyle(fontSize: 13, color: _muted)),
          ],
        ),
        SizedBox(
          width: 220,
          child: TextField(
            controller: _silverCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: fmt,
            onChanged: (_) => setState(() {}),
            decoration: deco('Silver rate per tola (Rs)', 'e.g. 3500'),
          ),
        ),
        SizedBox(
          width: 200,
          child: TextField(
            controller: _otherAssetsCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: fmt,
            onChanged: (_) => setState(() {}),
            decoration: deco('Other assets (Rs)', 'gold, etc.'),
          ),
        ),
        SizedBox(
          width: 200,
          child: TextField(
            controller: _otherLiabCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: fmt,
            onChanged: (_) => setState(() {}),
            decoration: deco('Other liabilities (Rs)', 'loans, etc.'),
          ),
        ),
        Tooltip(
          message: 'Refresh',
          child: InkWell(
            onTap: () => ref.invalidate(_zakatProvider(_basis)),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _border),
              ),
              child:
                  const Icon(Icons.refresh_rounded, size: 20, color: _primary),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(Map<String, dynamic> d) {
    final ho = Map<String, dynamic>.from(d['head_office'] as Map? ?? {});
    final branches = (d['branches'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final recv = d['receivables'] as Map?;
    final pay = d['payables'] as Map?;

    final hoCash = _n(ho, 'cash');
    final hoStock = _n(ho, 'stock');
    final brCash = branches.fold<double>(0, (s, b) => s + _n(b, 'cash'));
    final brBank = branches.fold<double>(0, (s, b) => s + _n(b, 'bank'));
    final brStock = branches.fold<double>(0, (s, b) => s + _n(b, 'stock'));
    final receivables = _n(recv, 'amount');
    final payables = _n(pay, 'amount');
    final otherAssets = _val(_otherAssetsCtrl);
    final otherLiab = _val(_otherLiabCtrl);

    final totalAssets = hoCash +
        brCash +
        brBank +
        hoStock +
        brStock +
        receivables +
        otherAssets;
    final totalLiab = payables + otherLiab;
    final net = totalAssets - totalLiab;

    final silverRate = _val(_silverCtrl);
    final nisab = silverRate * _silverNisabTola;
    final nisabKnown = silverRate > 0;
    final due = nisabKnown && net >= nisab && net > 0;
    final zakat = due ? net * _zakatRate : 0.0;

    const basisLabel = 'purchase price';

    final lines = <_Line>[
      _Line('Cash in hand — Head Office', hoCash, indent: true),
      _Line('Cash in hand — Branches', brCash, indent: true),
      _Line('Bank balance — Branches', brBank, indent: true),
      _Line('Stock — Head Office ($basisLabel)', hoStock, indent: true),
      _Line('Stock — Branches ($basisLabel)', brStock, indent: true),
      _Line('Receivables — customers (${fullNum(_n(recv, 'count'))})',
          receivables,
          indent: true),
      if (otherAssets > 0) _Line('Other assets', otherAssets, indent: true),
      _Line('Total Zakatable Assets', totalAssets, bold: true, top: true),
      _Line('Less: Company payables (${fullNum(_n(pay, 'count'))})', -payables,
          indent: true),
      if (otherLiab > 0)
        _Line('Less: Other liabilities', -otherLiab, indent: true),
      _Line('Net Zakatable Wealth', net, bold: true, top: true),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('As of ${d['as_of']}',
            style: const TextStyle(fontSize: 12, color: _muted)),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 16, children: [
          _KpiCard('Total Assets', _rs(totalAssets), _primary),
          _KpiCard('Liabilities', _rs(totalLiab), Colors.orange),
          _KpiCard('Net Zakatable Wealth', _rs(net), net >= 0 ? _green : _red),
          _KpiCard(
            'Zakat Payable (2.5%)',
            nisabKnown ? _rs(zakat) : '—',
            due ? _green : _muted,
            sub: !nisabKnown
                ? 'Enter silver rate to check nisab'
                : due
                    ? 'Nisab reached'
                    : 'Below nisab — no zakat due',
          ),
        ]),
        const SizedBox(height: 20),
        _Card(
          title: 'Zakat Calculation',
          subtitle: nisabKnown
              ? 'Nisab = $_silverNisabTola tola silver × Rs ${fullNum(silverRate)} = ${_rs(nisab)}'
              : 'Nisab (silver, $_silverNisabTola tola) needs the silver rate above',
          child: Column(children: [for (final l in lines) _LineRow(l)]),
        ),
        const SizedBox(height: 20),
        _Card(
          title: 'Branch-wise Breakup',
          subtitle: 'Head office is listed first',
          child: _SimpleTable(
            headers: const ['Location', 'Cash', 'Bank', 'Stock', 'Total'],
            rows: [
              [
                'Head Office',
                _rs(hoCash),
                '—',
                _rs(hoStock),
                _rs(hoCash + hoStock),
              ],
              for (final b in branches)
                [
                  '${b['name']}',
                  _rs(_n(b, 'cash')),
                  _rs(_n(b, 'bank')),
                  _rs(_n(b, 'stock')),
                  _rs(_n(b, 'cash') + _n(b, 'bank') + _n(b, 'stock')),
                ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Note: zakat is due only after the wealth stays above nisab for one '
          'lunar year. Please confirm the final amount with your scholar.',
          style: TextStyle(fontSize: 12, color: _muted),
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label, value;
  final String? sub;
  final Color color;
  const _KpiCard(this.label, this.value, this.color, {this.sub});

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
          Text(label, style: const TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          ),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(sub!, style: const TextStyle(fontSize: 11, color: _muted)),
          ],
        ],
      ),
    );
  }
}

class _Line {
  final String label;
  final double amount;
  final bool bold, indent, top;
  const _Line(this.label, this.amount,
      {this.bold = false, this.indent = false, this.top = false});
}

class _LineRow extends StatelessWidget {
  final _Line l;
  const _LineRow(this.l);

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 13.5,
      fontWeight: l.bold ? FontWeight.w700 : FontWeight.w400,
      color: _ink,
    );
    return Container(
      padding: EdgeInsets.fromLTRB(l.indent ? 16 : 0, 9, 0, 9),
      decoration: BoxDecoration(
        border: Border(
          top: l.top ? const BorderSide(color: _border) : BorderSide.none,
        ),
      ),
      child: Row(children: [
        Expanded(child: Text(l.label, style: style)),
        Text(l.amount < 0 ? '- ${_rs(-l.amount)}' : _rs(l.amount),
            style: style),
      ]),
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

class _SimpleTable extends StatelessWidget {
  final List<String> headers;
  final List<List<String>> rows;
  const _SimpleTable({required this.headers, required this.rows});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 40,
        dataRowMinHeight: 38,
        dataRowMaxHeight: 38,
        columnSpacing: 28,
        columns: [
          for (var i = 0; i < headers.length; i++)
            DataColumn(
              numeric: i > 0,
              label: Text(headers[i],
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700)),
            ),
        ],
        rows: [
          for (final r in rows)
            DataRow(cells: [
              for (final c in r)
                DataCell(Text(c,
                    style: const TextStyle(fontSize: 12.5, color: _ink))),
            ]),
        ],
      ),
    );
  }
}
