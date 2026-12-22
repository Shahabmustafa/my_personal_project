import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:safishoe_app/core/pagination/load_more_list_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/model/head_office_cash_counter_model.dart';
import '../providers/head_office_cash_counter_provider.dart';
import '../providers/head_office_cash_counter_state.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/widget/cash_counter_bar_chart.dart';
import '../../../report/presentation/widgets/report_detail_panel.dart';
import 'package:safishoe_app/core/widget/error_view.dart' as shared;
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';

class HeadOfficeCashCounterScreen extends ConsumerStatefulWidget {
  const HeadOfficeCashCounterScreen({super.key});

  @override
  ConsumerState<HeadOfficeCashCounterScreen> createState() =>
      _HeadOfficeCashCounterScreenState();
}

class _HeadOfficeCashCounterScreenState
    extends ConsumerState<HeadOfficeCashCounterScreen> {
  String _searchQuery = '';

  /// Row tap par right-side slider mein iska bar graph dikhta hai.
  HeadOfficeCashCounterModel? _selected;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(headOfficeCashCounterProvider.notifier).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(headOfficeCashCounterProvider);
    final isMobile = MediaQuery.of(context).size.width < 768;

    ref.listen<HeadOfficeCashCounterState>(headOfficeCashCounterProvider,
        (_, next) {
      if (next.status == HeadOfficeCashCounterStatus.error &&
          next.errorMessage != null) {
        AppToast.error(next.errorMessage!);
      }
    });

    final filtered = state.records.where((r) {
      final q = _searchQuery.toLowerCase();
      if (q.isEmpty) return true;
      final dateStr =
          '${r.counterDate.day.toString().padLeft(2, '0')}/${r.counterDate.month.toString().padLeft(2, '0')}/${r.counterDate.year}';
      return dateStr.contains(q) ||
          r.netAmount.toString().contains(q) ||
          r.totalPurchase.toString().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: Stack(children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Head Office Cash Counter',
                        style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                    Text(
                        '${state.records.length} record${state.records.length == 1 ? '' : 's'}',
                        style: const TextStyle(
                            fontSize: 13, color: Color(0xFF8A8FA3))),
                  ],
                ),
                const Spacer(),
                _ActionButton(
                  label: 'Cash In',
                  icon: AppIcons.addCircleOutline,
                  color: const Color(0xFF22A06B),
                  compact: isMobile,
                  onTap: () => _openCashDialog(isIn: true),
                ),
                const SizedBox(width: 8),
                _ActionButton(
                  label: 'Cash Out',
                  icon: AppIcons.removeCircleOutline,
                  color: const Color(0xFFE2483D),
                  compact: isMobile,
                  onTap: () => _openCashDialog(isIn: false),
                ),
                const SizedBox(width: 8),
                RefreshIconButton(onRefresh: () => ref.read(headOfficeCashCounterProvider.notifier).load()),
              ],
            ),
          ),

          if (!state.isLoading && state.records.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: isMobile
                  ? Column(
                      children: [
                        Row(children: [
                          Expanded(
                              child: _SummaryCard(
                                  label: 'Total Purchase',
                                  amount: state.totalPurchase,
                                  icon: AppIcons.shoppingCartOutlined,
                                  color: const Color(0xFF22A06B))),
                          const SizedBox(width: 12),
                          Expanded(
                              child: _SummaryCard(
                                  label: 'Total Return',
                                  amount: state.totalReturn,
                                  icon: AppIcons.assignmentReturnOutlined,
                                  color: const Color(0xFFE2483D))),
                        ]),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(
                              child: _SummaryCard(
                                  label: 'Total Expense',
                                  amount: state.totalExpense,
                                  icon: AppIcons.receiptLongOutlined,
                                  color: const Color(0xFFE56A00))),
                          const SizedBox(width: 12),
                          Expanded(
                              child: _SummaryCard(
                                  label: 'Net Amount',
                                  amount: state.totalNetAmount,
                                  icon: AppIcons.monetizationOnOutlined,
                                  color: AppColors.lightPrimary)),
                        ]),
                      ],
                    )
                  : Row(children: [
                      Expanded(
                          child: _SummaryCard(
                              label: 'Total Purchase',
                              amount: state.totalPurchase,
                              icon: AppIcons.shoppingCartOutlined,
                              color: const Color(0xFF22A06B))),
                      const SizedBox(width: 14),
                      Expanded(
                          child: _SummaryCard(
                              label: 'Total Return',
                              amount: state.totalReturn,
                              icon: AppIcons.assignmentReturnOutlined,
                              color: const Color(0xFFE2483D))),
                      const SizedBox(width: 14),
                      Expanded(
                          child: _SummaryCard(
                              label: 'Total Expense',
                              amount: state.totalExpense,
                              icon: AppIcons.receiptLongOutlined,
                              color: const Color(0xFFE56A00))),
                      const SizedBox(width: 14),
                      Expanded(
                          child: _SummaryCard(
                              label: 'Net Amount',
                              amount: state.totalNetAmount,
                              icon: AppIcons.monetizationOnOutlined,
                              color: AppColors.lightPrimary)),
                    ]),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: TextField(cursorHeight: 16, 
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: _searchDecor('Search by date or amount...'),
            ),
          ),

          Expanded(
            child: state.isLoading
                ? const AppLoading()
                // A failed add/edit/delete only shows the snackbar; keep the list.
                : state.status == HeadOfficeCashCounterStatus.error && state.records.isEmpty
                    ? _ErrorView(
                        message:
                            state.errorMessage ?? 'Error loading records',
                        onRetry: () =>
                            ref.read(headOfficeCashCounterProvider.notifier).load(),
                      )
                    : filtered.isEmpty
                        ? const _EmptyView()
                        : isMobile
                            ? _MobileList(records: filtered, onTap: _select)
                            : _DesktopTable(records: filtered, onTap: _select),
          ),
        ],
      ),
      if (_selected != null)
        ReportDetailOverlay(
          title: 'Head Office Cash Counter',
          subtitle: _fmtDate(_selected!.counterDate),
          accent: AppColors.lightPrimary,
          onClose: () => setState(() => _selected = null),
          child: CashCounterBarChart(bars: [
            CashCounterBar('Purchase', 'Total Purchase', _selected!.totalPurchase,
                const Color(0xFF22A06B)),
            CashCounterBar('Return', 'Total Return',
                _selected!.totalReturnPurchase, const Color(0xFFE2483D)),
            CashCounterBar(
                'Expense', 'Expense', _selected!.expense, const Color(0xFFE56A00)),
            CashCounterBar('Salary', 'Salary Payments',
                _selected!.salaryPayment, const Color(0xFF7B4FD8)),
            CashCounterBar('Branch Pay', 'Branch Payments',
                _selected!.branchPayments, const Color(0xFF0E9AA7)),
            CashCounterBar('Cash In', 'Cash In', _selected!.cashIn,
                const Color(0xFF2E7D32)),
            CashCounterBar('Cash Out', 'Cash Out', _selected!.cashOut,
                const Color(0xFFC62828)),
            CashCounterBar('Net', 'Net Amount', _selected!.netAmount,
                AppColors.lightPrimary),
          ]),
        ),
      ]),
    );
  }

  void _select(HeadOfficeCashCounterModel r) => setState(() => _selected = r);

  Future<void> _openCashDialog({required bool isIn}) async {
    final state = ref.read(headOfficeCashCounterProvider);
    final cashInHand =
        state.records.isNotEmpty ? state.records.first.netAmount : 0.0;
    final msg = await showDialog<String>(
      context: context,
      builder: (_) => _CashInOutDialog(isIn: isIn, cashInHand: cashInHand),
    );
    if (msg != null && mounted) AppToast.success(msg);
  }
}

// ── Header action button ──────────────────────────────────────────────────────

class _ActionButton extends StatelessWidget {
  final String label;
  final String icon;
  final Color color;
  final bool compact;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Tooltip(
        message: label,
        child: IconButton(
          onPressed: onTap,
          style: IconButton.styleFrom(
              backgroundColor: color.withValues(alpha: 0.1)),
          icon: AppIcon(icon, color: color, size: 20),
        ),
      );
    }
    return ElevatedButton.icon(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: AppIcon(icon, color: Colors.white, size: 18),
      label: Text(label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    );
  }
}

// ── Cash In / Cash Out dialog ─────────────────────────────────────────────────

class _CashInOutDialog extends ConsumerStatefulWidget {
  final bool isIn;
  final double cashInHand;
  const _CashInOutDialog({required this.isIn, required this.cashInHand});

  @override
  ConsumerState<_CashInOutDialog> createState() => _CashInOutDialogState();
}

class _CashInOutDialogState extends ConsumerState<_CashInOutDialog> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter a valid amount');
      return;
    }
    if (!widget.isIn && amount > widget.cashInHand) {
      setState(() => _error =
          'Not enough cash in hand (Rs. ${_fmtAmt(widget.cashInHand)})');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await ref.read(headOfficeCashCounterProvider.notifier).cashInOut(
          isIn: widget.isIn,
          amount: amount,
          note: _noteCtrl.text.trim(),
        );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pop(widget.isIn
        ? 'Rs. ${_fmtAmt(amount)} added to cash counter'
        : 'Rs. ${_fmtAmt(amount)} taken out of cash counter');
  }

  @override
  Widget build(BuildContext context) {
    final color =
        widget.isIn ? const Color(0xFF22A06B) : const Color(0xFFE2483D);
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(children: [
        AppIcon(
            widget.isIn
                ? AppIcons.addCircleOutline
                : AppIcons.removeCircleOutline,
            color: color,
            size: 22),
        const SizedBox(width: 8),
        Text(widget.isIn ? 'Cash In' : 'Cash Out',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      ]),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Cash in hand: Rs. ${_fmtAmt(widget.cashInHand)}',
                style: const TextStyle(fontSize: 13, color: Color(0xFF8A8FA3))),
            const SizedBox(height: 14),
            TextField(
              controller: _amountCtrl,
              autofocus: true,
              cursorHeight: 16,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              onSubmitted: (_) => _save(),
              decoration: _fieldDecor('Amount'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              cursorHeight: 16,
              maxLines: 2,
              decoration: _fieldDecor('Note (optional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFFE2483D))),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)),
          ),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : Text(widget.isIn ? 'Add Cash' : 'Take Out'),
        ),
      ],
    );
  }
}

InputDecoration _fieldDecor(String label) => InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF8A8FA3)),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE7E9F0))),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE7E9F0))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide:
              const BorderSide(color: AppColors.lightPrimary, width: 1.5)),
    );

// ── Summary Card ──────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final String label;
  final double amount;
  final String icon;
  final Color color;

  const _SummaryCard({
    required this.label,
    required this.amount,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: AppIcon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8A8FA3),
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(
                  'Rs. ${_fmt(amount)}',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: color),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _fmt(double v) {
    if (v == v.truncate()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(2);
  }
}

// ── Desktop Table ─────────────────────────────────────────────────────────────

class _DesktopTable extends StatelessWidget {
  final List<HeadOfficeCashCounterModel> records;
  final ValueChanged<HeadOfficeCashCounterModel> onTap;

  const _DesktopTable({required this.records, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.zero,
          border: Border.all(color: const Color(0xFFE7E9F0)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.zero,
          child: Column(
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: AppColors.lightPrimary,
                  border:
                      Border(bottom: BorderSide(color: Color(0xFFE7E9F0))),
                ),
                child: const Row(children: [
                  _TH('Date', flex: 2),
                  _TH('Total Purchase', flex: 2),
                  _TH('Total Return', flex: 2),
                  _TH('Expense', flex: 2),
                  _TH('Salary', flex: 2),
                  _TH('Branch Payment', flex: 2),
                  _TH('Cash In', flex: 2),
                  _TH('Cash Out', flex: 2),
                  _TH('Net Amount', flex: 2),
                ]),
              ),
              Expanded(
                child: LoadMoreListView(
                  itemCount: records.length,
                  itemBuilder: (_, i) {
                    final r = records[i];
                    final isLast = i == records.length - 1;
                    return InkWell(
                      onTap: () => onTap(r),
                      child: Container(
                      decoration: BoxDecoration(
                        border: isLast
                            ? null
                            : const Border(
                                bottom:
                                    BorderSide(color: Color(0xFFE7E9F0))),
                      ),
                      child: Row(children: [
                        Expanded(
                          flex: 2,
                          child: _TD(
                              child: Row(children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAEFFD),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _fmtDate(r.counterDate),
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lightPrimary),
                              ),
                            ),
                          ])),
                        ),
                        Expanded(
                          flex: 2,
                          child: _TD(
                              child: Text(
                            'Rs. ${_fmtAmt(r.totalPurchase)}',
                            style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF22A06B),
                                fontWeight: FontWeight.w500),
                          )),
                        ),
                        Expanded(
                          flex: 2,
                          child: _TD(
                              child: Text(
                            'Rs. ${_fmtAmt(r.totalReturnPurchase)}',
                            style: TextStyle(
                                fontSize: 13,
                                color: r.totalReturnPurchase > 0
                                    ? const Color(0xFFE2483D)
                                    : const Color(0xFF8A8FA3),
                                fontWeight: FontWeight.w500),
                          )),
                        ),
                        Expanded(
                          flex: 2,
                          child: _TD(
                              child: Text(
                            'Rs. ${_fmtAmt(r.expense)}',
                            style: TextStyle(
                                fontSize: 13,
                                color: r.expense > 0
                                    ? const Color(0xFFE56A00)
                                    : const Color(0xFF8A8FA3),
                                fontWeight: FontWeight.w500),
                          )),
                        ),
                        Expanded(
                          flex: 2,
                          child: _TD(
                              child: Text(
                            'Rs. ${_fmtAmt(r.salaryPayment)}',
                            style: TextStyle(
                                fontSize: 13,
                                color: r.salaryPayment > 0
                                    ? const Color(0xFF7B4FD8)
                                    : const Color(0xFF8A8FA3),
                                fontWeight: FontWeight.w500),
                          )),
                        ),
                        Expanded(
                          flex: 2,
                          child: _TD(
                              child: Text(
                            'Rs. ${_fmtAmt(r.branchPayments)}',
                            style: TextStyle(
                                fontSize: 13,
                                color: r.branchPayments > 0
                                    ? const Color(0xFF0E9AA7)
                                    : const Color(0xFF8A8FA3),
                                fontWeight: FontWeight.w500),
                          )),
                        ),
                        Expanded(
                          flex: 2,
                          child: _TD(
                              child: Text(
                            'Rs. ${_fmtAmt(r.cashIn)}',
                            style: TextStyle(
                                fontSize: 13,
                                color: r.cashIn > 0
                                    ? const Color(0xFF2E7D32)
                                    : const Color(0xFF8A8FA3),
                                fontWeight: FontWeight.w500),
                          )),
                        ),
                        Expanded(
                          flex: 2,
                          child: _TD(
                              child: Text(
                            'Rs. ${_fmtAmt(r.cashOut)}',
                            style: TextStyle(
                                fontSize: 13,
                                color: r.cashOut > 0
                                    ? const Color(0xFFC62828)
                                    : const Color(0xFF8A8FA3),
                                fontWeight: FontWeight.w500),
                          )),
                        ),
                        Expanded(
                          flex: 2,
                          child: _TD(
                              child: Text(
                            'Rs. ${_fmtAmt(r.netAmount)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: AppColors.lightPrimary),
                          )),
                        ),
                      ]),
                    ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Mobile List ───────────────────────────────────────────────────────────────

class _MobileList extends StatelessWidget {
  final List<HeadOfficeCashCounterModel> records;
  final ValueChanged<HeadOfficeCashCounterModel> onTap;

  const _MobileList({required this.records, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return LoadMoreListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: records.length,
      itemBuilder: (_, i) {
        final r = records[i];
        return GestureDetector(
          onTap: () => onTap(r),
          child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE7E9F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAEFFD),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _fmtDate(r.counterDate),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppColors.lightPrimary),
                ),
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFFE7E9F0)),
              const SizedBox(height: 12),
              _MobileRow(
                icon: AppIcons.shoppingCartOutlined,
                label: 'Purchase',
                value: 'Rs. ${_fmtAmt(r.totalPurchase)}',
                valueColor: const Color(0xFF22A06B),
              ),
              const SizedBox(height: 8),
              _MobileRow(
                icon: AppIcons.assignmentReturnOutlined,
                label: 'Return',
                value: 'Rs. ${_fmtAmt(r.totalReturnPurchase)}',
                valueColor: r.totalReturnPurchase > 0
                    ? const Color(0xFFE2483D)
                    : const Color(0xFF8A8FA3),
              ),
              const SizedBox(height: 8),
              _MobileRow(
                icon: AppIcons.receiptLongOutlined,
                label: 'Expense',
                value: 'Rs. ${_fmtAmt(r.expense)}',
                valueColor: r.expense > 0
                    ? const Color(0xFFE56A00)
                    : const Color(0xFF8A8FA3),
              ),
              const SizedBox(height: 8),
              _MobileRow(
                icon: AppIcons.paymentsOutlined,
                label: 'Salary',
                value: 'Rs. ${_fmtAmt(r.salaryPayment)}',
                valueColor: r.salaryPayment > 0
                    ? const Color(0xFF7B4FD8)
                    : const Color(0xFF8A8FA3),
              ),
              const SizedBox(height: 8),
              _MobileRow(
                icon: AppIcons.monetizationOnOutlined,
                label: 'Branch Payment',
                value: 'Rs. ${_fmtAmt(r.branchPayments)}',
                valueColor: r.branchPayments > 0
                    ? const Color(0xFF0E9AA7)
                    : const Color(0xFF8A8FA3),
              ),
              const SizedBox(height: 8),
              _MobileRow(
                icon: AppIcons.addCircleOutline,
                label: 'Cash In',
                value: 'Rs. ${_fmtAmt(r.cashIn)}',
                valueColor: r.cashIn > 0
                    ? const Color(0xFF2E7D32)
                    : const Color(0xFF8A8FA3),
              ),
              const SizedBox(height: 8),
              _MobileRow(
                icon: AppIcons.removeCircleOutline,
                label: 'Cash Out',
                value: 'Rs. ${_fmtAmt(r.cashOut)}',
                valueColor: r.cashOut > 0
                    ? const Color(0xFFC62828)
                    : const Color(0xFF8A8FA3),
              ),
              const SizedBox(height: 8),
              _MobileRow(
                icon: AppIcons.monetizationOnOutlined,
                label: 'Net Amount',
                value: 'Rs. ${_fmtAmt(r.netAmount)}',
                valueColor: AppColors.lightPrimary,
              ),
            ],
          ),
        ),
        );
      },
    );
  }
}

class _MobileRow extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  final Color valueColor;

  const _MobileRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AppIcon(icon, size: 14, color: const Color(0xFF8A8FA3)),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF8A8FA3))),
        const Spacer(),
        Text(value,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: valueColor)),
      ],
    );
  }
}

// ── Helper functions ──────────────────────────────────────────────────────────

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String _fmtAmt(double v) {
  if (v == v.truncate()) return v.toStringAsFixed(0);
  return v.toStringAsFixed(2);
}

// ── Shared small widgets ──────────────────────────────────────────────────────

class _TH extends StatelessWidget {
  final String text;
  final int flex;
  const _TH(this.text, {this.flex = 1});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(text,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                letterSpacing: 0.3)),
      ),
    );
  }
}

class _TD extends StatelessWidget {
  final Widget child;
  const _TD({required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: child,
    );
  }
}

class _ErrorView extends StatelessWidget {
  final Object? message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) =>
      shared.ErrorView(error: message, onRetry: onRetry);
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(AppIcons.accountBalanceWalletOutlined,
                size: 48, color: Colors.grey[300]),
            const SizedBox(height: 12),
            const Text('No cash counter records found',
                style: TextStyle(color: Color(0xFF8A8FA3))),
          ]),
    );
  }
}

InputDecoration _searchDecor(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF8A8FA3)),
      prefixIcon:
          const TextFieldIcon(AppIcons.search, size: 18, color: Color(0xFF8A8FA3)),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE7E9F0))),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE7E9F0))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.lightPrimary, width: 1.5)),
    );
