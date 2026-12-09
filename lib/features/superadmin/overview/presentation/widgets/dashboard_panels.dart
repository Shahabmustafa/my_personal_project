import 'package:flutter/material.dart';
import 'package:safishoe_app/core/widget/dash_charts.dart' show fullNum;

// Head office aur branch dashboard ke mushtarka hisse.

String dashPkr(double v) => 'Rs ${fullNum(v)}';

const _ink = Color(0xFF1A1D23);
const _muted = Color(0xFF6B7280);
const _border = Color(0xFFDDE0E6);

final _panel = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(6),
  border: Border.all(color: _border),
);

/// Ek hi patti mein saare figures — alag alag cards nahi.
class DashSummaryStrip extends StatelessWidget {
  final List<(String, String)> items;
  const DashSummaryStrip({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _panel,
      child: LayoutBuilder(
        builder: (context, box) {
          final cols = box.maxWidth >= 760
              ? items.length
              : box.maxWidth >= 420
              ? 3
              : 2;
          return Wrap(
            children: [
              for (final (label, value) in items)
                SizedBox(
                  width: (box.maxWidth / cols).floorToDouble(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(fontSize: 12, color: _muted),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            value,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: _ink,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PanelTitle extends StatelessWidget {
  final String title;
  final String period;
  const _PanelTitle(this.title, this.period);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
          ),
        ),
        Text(period, style: const TextStyle(fontSize: 12, color: _muted)),
      ],
    ),
  );
}

/// Naam / invoices / sale — seedhi table, neeche total.
class DashSalesTable extends StatelessWidget {
  final List<({String name, int invoices, double amount})> rows;
  final String title;
  final String period;

  /// Pehle column ka naam ("Branch", "Staff").
  final String nameHeader;
  final String emptyText;

  const DashSalesTable({
    super.key,
    required this.rows,
    required this.title,
    required this.period,
    required this.nameHeader,
    required this.emptyText,
  });

  Widget _line(
    String name,
    String invoices,
    String amount, {
    Color color = _ink,
    FontWeight weight = FontWeight.w400,
  }) {
    final style = TextStyle(
      fontSize: 13,
      color: color,
      fontWeight: weight,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(name, style: style, overflow: TextOverflow.ellipsis),
          ),
          SizedBox(
            width: 70,
            child: Text(invoices, style: style, textAlign: TextAlign.right),
          ),
          SizedBox(
            width: 110,
            child: Text(amount, style: style, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelTitle(title, period),
          _line(nameHeader, 'Invoices', 'Sale', color: _muted),
          for (final r in rows)
            _line(r.name, '${r.invoices}', dashPkr(r.amount)),
          if (rows.isEmpty)
            _line(emptyText, '', '', color: _muted)
          else
            _line(
              'Total',
              '${rows.fold<int>(0, (s, r) => s + r.invoices)}',
              dashPkr(rows.fold<double>(0, (s, r) => s + r.amount)),
              weight: FontWeight.w600,
            ),
        ],
      ),
    );
  }
}

class DashTopArticle extends StatelessWidget {
  final ({String name, int quantity, double amount})? article;
  final String period;
  const DashTopArticle({
    super.key,
    required this.article,
    required this.period,
  });

  @override
  Widget build(BuildContext context) {
    final a = article;
    return Container(
      decoration: _panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelTitle('Top selling article', period),
          const Divider(height: 1, color: _border),
          Padding(
            padding: const EdgeInsets.all(16),
            child: a == null
                ? const Text(
                    'No sales yet',
                    style: TextStyle(fontSize: 13, color: _muted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${a.quantity} pairs · ${dashPkr(a.amount)}',
                        style: const TextStyle(fontSize: 13, color: _muted),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
