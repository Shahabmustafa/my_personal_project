import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:safishoe_app/core/widget/app_icon.dart';

/// Save se pehle ka confirm dialog — sale invoice / return / exchange teeno
/// mein same. Upar read-only amount fields (sub total, discount, total),
/// neeche cashier "Customer Paid" likhta hai to "Return Amount" (wapis dene
/// wali raqam) khud nikal aati hai.
///
/// [cashDue] null ho (card payment, refund, even exchange) to paid/return
/// fields nahi dikhte. Paid kam ho to confirm band rehta hai.
class SettlementDialog extends StatefulWidget {
  final String title;
  final String icon;
  final Color color;

  /// Read-only rows, upar se neeche — aakhri row highlight hoti hai.
  final List<(String, double)> rows;

  /// Chhoti line: kitni pairs, kis payment type par.
  final String summary;

  /// Customer se cash mein kitna lena hai. null = paid/return fields hide.
  final double? cashDue;

  /// Payment split (e.g. Cash / Card) — receipt card ke neeche tiles.
  final List<(String, double)> breakdown;

  /// cash_card: total jo cash + card mein baantna hai. Dialog khud Cash
  /// Amount maangta hai, Card = total - cash.
  final double? splitTotal;

  /// Confirm par chuni hui cash amount (sirf [splitTotal] ke saath).
  final void Function(double cash)? onCashAmount;

  const SettlementDialog({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.rows,
    required this.summary,
    this.cashDue,
    this.breakdown = const [],
    this.splitTotal,
    this.onCashAmount,
  });

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String icon,
    required Color color,
    required List<(String, double)> rows,
    required String summary,
    double? cashDue,
    List<(String, double)> breakdown = const [],
    double? splitTotal,
    void Function(double cash)? onCashAmount,
  }) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (_) => SettlementDialog(
        title: title,
        icon: icon,
        color: color,
        rows: rows,
        summary: summary,
        cashDue: cashDue,
        breakdown: breakdown,
        splitTotal: splitTotal,
        onCashAmount: onCashAmount,
      ),
    );
    return r == true;
  }

  @override
  State<SettlementDialog> createState() => _SettlementDialogState();
}

class _SettlementDialogState extends State<SettlementDialog> {
  final _paidCtrl = TextEditingController();

  double get _paid => double.tryParse(_paidCtrl.text.trim()) ?? 0;
  bool get _hasPaid => _paidCtrl.text.trim().isNotEmpty;

  /// Paid khali ho to exact maana jata hai.
  bool get _splitValid {
    final t = widget.splitTotal;
    return t == null || (_paid > 0 && _paid < t);
  }

  void _confirm() {
    if (widget.splitTotal != null) widget.onCashAmount?.call(_paid);
    Navigator.pop(context, true);
  }

  bool get _canConfirm {
    if (widget.splitTotal != null) return _splitValid;
    final due = widget.cashDue;
    if (due == null || !_hasPaid) return true;
    return _paid >= due;
  }

  @override
  void dispose() {
    _paidCtrl.dispose();
    super.dispose();
  }

  String _fmt(double v) => v.toStringAsFixed(0);

  static const _navy = Color(0xFF0B1F3A);

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      t,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Colors.grey.shade600,
        letterSpacing: 0.3,
      ),
    ),
  );

  Widget _line(String label, double value, {Color? color, bool minus = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
          ),
          const Spacer(),
          Text(
            '${minus && value > 0 ? '- ' : ''}Rs. ${_fmt(value)}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, double amount) {
    return ActionChip(
      label: Text(label),
      visualDensity: VisualDensity.compact,
      backgroundColor: Colors.grey.shade100,
      side: BorderSide(color: Colors.grey.shade300),
      onPressed: () {
        _paidCtrl.text = _fmt(amount);
        _paidCtrl.selection = TextSelection.collapsed(
          offset: _paidCtrl.text.length,
        );
        setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final due = widget.cashDue;
    final rows = widget.rows;
    final last = rows.last;
    final top = rows.sublist(0, rows.length - 1);
    final short = due != null && _hasPaid && _paid < due;
    final change = due == null || !_hasPaid ? 0.0 : (_paid - due).abs();
    final resultColor = short ? Colors.red.shade600 : Colors.orange.shade800;

    final quick = <double>[
      if (due != null)
        for (final n in const [500, 1000, 5000, 10000])
          if (n >= due) n.toDouble(),
    ].take(3).toList();

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: AppIcon(widget.icon, color: widget.color, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.summary,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < top.length; i++)
                      _line(
                        top[i].$1,
                        top[i].$2,
                        minus: top[i].$1 == 'Discount',
                        color: top[i].$1 == 'Discount'
                            ? Colors.orange.shade800
                            : null,
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Divider(height: 1, color: Colors.grey.shade300),
                    ),
                    Row(
                      children: [
                        Text(
                          last.$1,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Rs. ${_fmt(last.$2)}',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: widget.color,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.breakdown.isNotEmpty) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (var i = 0; i < widget.breakdown.length; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blueGrey.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.blueGrey.shade100),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.breakdown[i].$1.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                  color: Colors.blueGrey.shade600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Rs. ${_fmt(widget.breakdown[i].$2)}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              if (widget.splitTotal != null) ...[
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('CASH AMOUNT'),
                          TextField(
                            controller: _paidCtrl,
                            autofocus: true,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.]'),
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) {
                              if (_canConfirm) _confirm();
                            },
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                            decoration: InputDecoration(
                              hintText: '0',
                              prefixText: 'Rs. ',
                              prefixStyle: TextStyle(
                                fontSize: 16,
                                color: Colors.grey.shade600,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: _navy,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('CARD AMOUNT'),
                          Container(
                            height: 58,
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: Colors.blueGrey.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.blueGrey.shade200,
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Rs. ${_fmt((widget.splitTotal! - _paid).clamp(0, widget.splitTotal!).toDouble())}',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.blueGrey.shade800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_hasPaid && !_splitValid)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Cash must be between 0 and Rs. ${_fmt(widget.splitTotal!)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.red.shade600,
                      ),
                    ),
                  ),
              ],
              if (due != null) ...[
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label(
                            widget.breakdown.isEmpty
                                ? 'CUSTOMER PAID (CASH)'
                                : 'CASH RECEIVED',
                          ),
                          TextField(
                            controller: _paidCtrl,
                            autofocus: true,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.]'),
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) {
                              if (_canConfirm) _confirm();
                            },
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                            decoration: InputDecoration(
                              hintText: _fmt(due),
                              prefixText: 'Rs. ',
                              prefixStyle: TextStyle(
                                fontSize: 16,
                                color: Colors.grey.shade600,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: _navy,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label(short ? 'STILL REMAINING' : 'RETURN AMOUNT'),
                          Container(
                            height: 58,
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: resultColor.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: resultColor),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Rs. ${_fmt(change)}',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  color: resultColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    _chip('Exact', due),
                    for (final q in quick) _chip(_fmt(q), q),
                  ],
                ),
              ],
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    autofocus: due == null,
                    onPressed: _canConfirm ? _confirm : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: widget.color,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Confirm & Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
