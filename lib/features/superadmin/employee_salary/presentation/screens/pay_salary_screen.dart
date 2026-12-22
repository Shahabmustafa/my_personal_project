import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/utils/date_format.dart' as dfmt;
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';
import '../../../../branch/shared/current_branch_provider.dart';
import '../../data/models/salary_pay_row.dart';
import '../providers/salary_pay_providers.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _fmt(double v) {
  final s = v == v.truncate() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  final parts = s.split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return parts.length > 1 ? '$whole.${parts[1]}' : whole;
}

String _rs(double v) => 'Rs. ${_fmt(v)}';

/// Head office admin: ek mahine ki salary + commission + pair incentive ka
/// total dekh kar "Pay Salary" — amount head office cash in hand se minus.
class PaySalaryScreen extends ConsumerStatefulWidget {
  /// Branch manager ka view: sirf apni branch ke employees, sirf advance (salary
  /// pay head office karta hai).
  final bool branchMode;
  const PaySalaryScreen({super.key, this.branchMode = false});

  @override
  ConsumerState<PaySalaryScreen> createState() => _PaySalaryScreenState();
}

class _PaySalaryScreenState extends ConsumerState<PaySalaryScreen> {
  late DateTime _month;
  late final DateTime _currentMonth;
  String _search = '';
  final Set<String> _paying = {};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _currentMonth = DateTime(now.year, now.month, 1);
    _month = _currentMonth;
  }

  bool get _isCurrent => _month == _currentMonth;

  /// Manager ke liye apni branch; head office ke liye null (sab).
  String? get _branch =>
      widget.branchMode ? ref.read(currentBranchIdProvider) : null;

  void _shift(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by, 1));

  void _refresh() {
    ref.invalidate(salaryPayListProvider((_month, _branch)));
    if (!widget.branchMode) ref.invalidate(salaryCashInHandProvider);
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    error ? AppToast.error(msg) : AppToast.success(msg);
  }

  Future<void> _pay(SalaryPayRow r, double cash) async {
    // Ek hi dialog: salary ka hisaab + advance (amount, note, history) + Pay.
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _PaySalaryDialog(
        row: r,
        month: _month,
        cash: cash,
        canPay: !widget.branchMode && _isCurrent && !r.paid,
        branchMode: widget.branchMode,
        branchId: _branch,
      ),
    );
    _refresh();
    if (ok != true) return;
    setState(() => _paying.add(r.employeeSalaryId));
    try {
      await ref
          .read(salaryPayDatasourceProvider)
          .pay(r.employeeSalaryId, _month);
      _snack('Salary paid to ${r.username}');
    } catch (e) {
      _snack(friendlyError(e, prefix: 'Error: '), error: true);
    } finally {
      if (mounted) setState(() => _paying.remove(r.employeeSalaryId));
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final branch = widget.branchMode ? ref.watch(currentBranchIdProvider) : null;
    final listAsync = ref.watch(salaryPayListProvider((_month, branch)));
    final cash = widget.branchMode
        ? 0.0
        : (ref.watch(salaryCashInHandProvider).value ?? 0);
    final isMobile = MediaQuery.of(context).size.width < 900;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
            child: Wrap(
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.branchMode ? 'Salary & Advance' : 'Pay Salary',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      widget.branchMode
                          ? 'Your branch employees — give salary advance'
                          : 'Salary + commission + pair incentive',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF8A8FA3),
                      ),
                    ),
                  ],
                ),
                _MonthPicker(
                  label: '${_months[_month.month - 1]} ${_month.year}',
                  canNext: !_isCurrent,
                  onPrev: () => _shift(-1),
                  onNext: () => _shift(1),
                ),
                if (!widget.branchMode) _CashChip(cash: cash),
                RefreshIconButton(onRefresh: _refresh),
              ],
            ),
          ),
          Expanded(
            child: listAsync.when(
              loading: () => const AppLoading(),
              error: (e, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(friendlyError(e)),
                    const SizedBox(height: 8),
                    TextButton(onPressed: _refresh, child: const Text('Retry')),
                  ],
                ),
              ),
              data: (rows) {
                final q = _search.toLowerCase();
                final filtered = rows
                    .where(
                      (r) =>
                          r.username.toLowerCase().contains(q) ||
                          r.branchName.toLowerCase().contains(q),
                    )
                    .toList();
                final payable = rows
                    .where((r) => !r.paid)
                    .fold<double>(0, (s, r) => s + r.total);
                final paidTotal = rows
                    .where((r) => r.paid)
                    .fold<double>(0, (s, r) => s + r.total);
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: _SummaryCard(
                              label: 'To Pay',
                              value: _rs(payable),
                              color: const Color(0xFFE56A00),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _SummaryCard(
                              label: 'Paid',
                              value: _rs(paidTotal),
                              color: const Color(0xFF22A06B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                      child: TextField(
                        cursorHeight: 16,
                        onChanged: (v) => setState(() => _search = v),
                        decoration: InputDecoration(
                          hintText: 'Search by employee, branch...',
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFE7E9F0),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFE7E9F0),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text(
                                'No salary records for this month',
                                style: TextStyle(color: Color(0xFF8A8FA3)),
                              ),
                            )
                          : isMobile
                          ? _MobileList(
                              rows: filtered,
                              paying: _paying,
                              canPay: _isCurrent,
                              payLabel: widget.branchMode
                                  ? 'Advance'
                                  : 'Pay Salary',
                              onPay: (r) => _pay(r, cash),
                            )
                          : _DesktopTable(
                              rows: filtered,
                              paying: _paying,
                              canPay: _isCurrent,
                              payLabel: widget.branchMode
                                  ? 'Advance'
                                  : 'Pay Salary',
                              onPay: (r) => _pay(r, cash),
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Header widgets ────────────────────────────────────────────────────────────

class _MonthPicker extends StatelessWidget {
  final String label;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  const _MonthPicker({
    required this.label,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Previous month',
            onPressed: onPrev,
            icon: const AppIcon(AppIcons.chevronLeft, size: 18),
          ),
          SizedBox(
            width: 130,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            onPressed: canNext ? onNext : null,
            icon: AppIcon(
              AppIcons.chevronRight,
              size: 18,
              color: canNext ? null : const Color(0xFFC3C7D4),
            ),
          ),
        ],
      ),
    );
  }
}

class _CashChip extends StatelessWidget {
  final double cash;
  const _CashChip({required this.cash});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        'Cash in hand: ${_rs(cash)}',
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.lightPrimary,
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _SummaryCard({
    required this.label,
    required this.value,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF8A8FA3)),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Pair cell text ────────────────────────────────────────────────────────────

String _pairLine(SalaryPayRow r) => '${r.netPairs} pairs × ${_fmt(r.pairRate)}';

// ── Desktop table ─────────────────────────────────────────────────────────────

class _DesktopTable extends StatelessWidget {
  final List<SalaryPayRow> rows;
  final Set<String> paying;
  final bool canPay;
  final void Function(SalaryPayRow) onPay;
  final String payLabel;
  const _DesktopTable({
    this.payLabel = 'Pay Salary',
    required this.rows,
    required this.paying,
    required this.canPay,
    required this.onPay,
  });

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
                  border: Border(bottom: BorderSide(color: Color(0xFFE7E9F0))),
                ),
                child: const Row(
                  children: [
                    _Cell('Employee', flex: 2, header: true),
                    _Cell('Branch', flex: 2, header: true),
                    _Cell('Salary', flex: 2, header: true),
                    _Cell('Net Sale', flex: 2, header: true),
                    _Cell('Commission', flex: 2, header: true),
                    _Cell('Pair', flex: 3, header: true),
                    _Cell('Advance', flex: 2, header: true),
                    _Cell('Total', flex: 2, header: true),
                    _Cell('Action', flex: 3, header: true),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (_, i) {
                    final r = rows[i];
                    return Container(
                      decoration: BoxDecoration(
                        color: i.isEven
                            ? Colors.white
                            : const Color(0xFFF7F8FC),
                        border: i == rows.length - 1
                            ? null
                            : const Border(
                                bottom: BorderSide(color: Color(0xFFE7E9F0)),
                              ),
                      ),
                      child: Row(
                        children: [
                          _Cell(
                            r.username.isEmpty ? '—' : r.username,
                            sub: r.role,
                            flex: 2,
                            bold: true,
                          ),
                          _Cell(r.branchName, flex: 2),
                          _Cell(_rs(r.salary), flex: 2),
                          _Cell(_rs(r.netSale), flex: 2),
                          _Cell(
                            _rs(r.commission),
                            sub: '${_fmt(r.commissionPercent)}%',
                            flex: 2,
                          ),
                          _Cell(
                            r.pairRate > 0 || r.pairAmount > 0
                                ? _rs(r.pairAmount)
                                : '—',
                            sub: r.pairPending
                                ? '${_pairLine(r)} · target not accepted'
                                : (r.pairRate > 0 ? _pairLine(r) : null),
                            subColor: r.pairPending
                                ? const Color(0xFFE56A00)
                                : null,
                            strike: r.pairPending,
                            flex: 3,
                          ),
                          _Cell(
                            r.advance > 0 ? '- ${_rs(r.advance)}' : '—',
                            color: r.advance > 0
                                ? const Color(0xFFE56A00)
                                : null,
                            flex: 2,
                          ),
                          _Cell(
                            _rs(r.total),
                            sub: r.advance > 0 ? 'after advance' : null,
                            flex: 2,
                            bold: true,
                            color: AppColors.lightPrimary,
                          ),
                          Expanded(
                            flex: 3,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: _PayAction(
                                  row: r,
                                  busy: paying.contains(r.employeeSalaryId),
                                  canPay: canPay,
                                  label: payLabel,
                                  onPay: () => onPay(r),
                                ),
                              ),
                            ),
                          ),
                        ],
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

class _Cell extends StatelessWidget {
  final String text;
  final String? sub;
  final Color? subColor;
  final Color? color;
  final int flex;
  final bool header;
  final bool bold;
  final bool strike;
  const _Cell(
    this.text, {
    this.sub,
    this.subColor,
    this.color,
    this.flex = 1,
    this.header = false,
    this.bold = false,
    this.strike = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: header ? 12 : 10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: header ? 12 : 13,
                fontWeight: header || bold ? FontWeight.w600 : FontWeight.w400,
                color: header
                    ? Colors.white
                    : (color ?? const Color(0xFF1F2430)),
                decoration: strike ? TextDecoration.lineThrough : null,
              ),
            ),
            if (sub != null && sub!.isNotEmpty)
              Text(
                sub!,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: subColor ?? const Color(0xFF8A8FA3),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PayAction extends StatelessWidget {
  final SalaryPayRow row;
  final bool busy;
  final bool canPay;
  final VoidCallback onPay;
  final String label;
  const _PayAction({
    this.label = 'Pay Salary',
    required this.row,
    required this.busy,
    required this.canPay,
    required this.onPay,
  });

  @override
  Widget build(BuildContext context) {
    if (row.paid) {
      // Paid row par click se hisaab aur advance history khulti hai.
      return InkWell(
        onTap: onPay,
        borderRadius: BorderRadius.circular(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(
                  AppIcons.checkCircleOutline,
                  size: 16,
                  color: Color(0xFF22A06B),
                ),
                SizedBox(width: 4),
                Text(
                  'Paid',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF22A06B),
                  ),
                ),
              ],
            ),
            if (row.paidAt != null)
              Text(
                dfmt.fmtDateOnly(row.paidAt!),
                style: const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3)),
              ),
          ],
        ),
      );
    }
    return ElevatedButton(
      onPressed: !canPay || busy ? null : onPay,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.lightPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(label),
    );
  }
}

// ── Mobile list ───────────────────────────────────────────────────────────────

class _MobileList extends StatelessWidget {
  final List<SalaryPayRow> rows;
  final Set<String> paying;
  final bool canPay;
  final void Function(SalaryPayRow) onPay;
  final String payLabel;
  const _MobileList({
    this.payLabel = 'Pay Salary',
    required this.rows,
    required this.paying,
    required this.canPay,
    required this.onPay,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final r = rows[i];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE7E9F0)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.username.isEmpty ? '—' : r.username,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${r.role} · ${r.branchName}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF8A8FA3),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _PayAction(
                    row: r,
                    busy: paying.contains(r.employeeSalaryId),
                    canPay: canPay,
                    label: payLabel,
                  onPay: () => onPay(r),
                  ),
                ],
              ),
              const Divider(height: 24),
              _Line('Salary', _rs(r.salary)),
              _Line('Net Sale', _rs(r.netSale)),
              _Line(
                'Commission (${_fmt(r.commissionPercent)}%)',
                _rs(r.commission),
              ),
              _Line(
                r.pairPending
                    ? 'Pair (target not accepted)'
                    : 'Pair (${_pairLine(r)})',
                _rs(r.pairAmount),
                dim: r.pairPending,
              ),
              if (r.advance > 0)
                _Line('Advance (deducted)', '- ${_rs(r.advance)}'),
              const Divider(height: 24),
              _Line('Total', _rs(r.total), bold: true),
            ],
          ),
        );
      },
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final bool dim;
  const _Line(this.label, this.value, {this.bold = false, this.dim = false});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 13,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      color: dim ? const Color(0xFF8A8FA3) : const Color(0xFF1F2430),
      decoration: dim ? TextDecoration.lineThrough : null,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: Color(0xFF8A8FA3)),
            ),
          ),
          Text(value, style: style),
        ],
      ),
    );
  }
}

// ── Pay Salary dialog (hisaab + advance + pay) ───────────────────────────────

class _PaySalaryDialog extends ConsumerStatefulWidget {
  final SalaryPayRow row;
  final DateTime month;
  final double cash;
  final bool canPay;

  /// Branch manager: cash/pay nahi, sirf hisaab + advance.
  final bool branchMode;
  final String? branchId;
  const _PaySalaryDialog({
    required this.row,
    required this.month,
    required this.cash,
    required this.canPay,
    this.branchMode = false,
    this.branchId,
  });

  @override
  ConsumerState<_PaySalaryDialog> createState() => _PaySalaryDialogState();
}

class _PaySalaryDialogState extends ConsumerState<_PaySalaryDialog> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  late Future<List<SalaryAdvanceEntry>> _history;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _history = _load();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<List<SalaryAdvanceEntry>> _load() => ref
      .read(salaryPayDatasourceProvider)
      .fetchAdvances(widget.row.employeeSalaryId);

  /// Advance ke baad hisaab (advance / total) turant naya dikhe.
  SalaryPayRow _liveRow() {
    final rows = ref.watch(salaryPayListProvider((widget.month, widget.branchId))).value;
    if (rows == null) return widget.row;
    return rows.firstWhere(
      (r) => r.employeeSalaryId == widget.row.employeeSalaryId,
      orElse: () => widget.row,
    );
  }

  Future<void> _giveAdvance(double cash) async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      setState(() => _error = 'Enter a valid advance amount');
      return;
    }
    if (!widget.branchMode && amount > cash) {
      setState(() => _error = 'Not enough cash in hand (${_rs(cash)})');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(salaryPayDatasourceProvider)
          .giveAdvance(widget.row.employeeSalaryId, amount, _noteCtrl.text);
      if (!mounted) return;
      AppToast.success(
        'Advance of ${_rs(amount)} given to ${widget.row.username}',
      );
      _amountCtrl.clear();
      _noteCtrl.clear();
      ref.invalidate(salaryPayListProvider((widget.month, widget.branchId)));
      if (!widget.branchMode) ref.invalidate(salaryCashInHandProvider);
      setState(() {
        _saving = false;
        _history = _load();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = friendlyError(e);
      });
    }
  }

  InputDecoration _decor(String label) => InputDecoration(
    labelText: label,
    isDense: true,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
  );

  @override
  Widget build(BuildContext context) {
    final row = _liveRow();
    final cash = widget.branchMode
        ? double.infinity
        : (ref.watch(salaryCashInHandProvider).value ?? widget.cash);
    final month = widget.month;
    final canPayNow = widget.canPay && row.total > 0 && row.total <= cash;

    return AlertDialog(
      title: Row(
        children: [
          AppIcon(
            AppIcons.accountBalanceWalletOutlined,
            color: AppColors.lightPrimary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              row.paid
                  ? 'Salary — ${row.username}'
                  : (widget.branchMode
                        ? 'Salary & advance — ${row.username}'
                        : 'Pay salary to ${row.username}?'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Line('Month', '${_months[month.month - 1]} ${month.year}'),
              _Line('Salary', _rs(row.salary)),
              _Line('Commission', _rs(row.commission)),
              _Line('Pair incentive', _rs(row.pairPayable)),
              if (row.pairPending)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Pair incentive is not included — the branch target is not accepted yet.',
                    style: TextStyle(fontSize: 11, color: Color(0xFFE56A00)),
                  ),
                ),
              if (row.advance > 0)
                _Line('Advance deducted', '- ${_rs(row.advance)}'),
              const Divider(height: 24),
              _Line('Total to pay', _rs(row.total), bold: true),
              if (!row.paid && !widget.branchMode)
                _Line('Cash in hand after', _rs(cash - row.total)),
              if (!row.paid && row.advance >= row.gross && row.advance > 0)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Advance is more than the salary due.',
                    style: TextStyle(fontSize: 11, color: Colors.red),
                  ),
                ),
              const Divider(height: 28),
              const Text(
                'Give Advance',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      cursorHeight: 16,
                      controller: _amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d*$'),
                        ),
                      ],
                      decoration: _decor('Amount').copyWith(prefixText: 'Rs. '),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      cursorHeight: 16,
                      controller: _noteCtrl,
                      decoration: _decor('Note (optional)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: _saving ? null : () => _giveAdvance(cash),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFE56A00),
                        side: const BorderSide(color: Color(0xFFE56A00)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Add'),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(color: Colors.red, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 6),
              const Text(
                "Saved as an expense and deducted from this employee's salary.",
                style: TextStyle(fontSize: 11.5, color: Color(0xFF8A8FA3)),
              ),
              const SizedBox(height: 14),
              const Text(
                'Advance history',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<SalaryAdvanceEntry>>(
                future: _history,
                builder: (_, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: AppLoading(),
                    );
                  }
                  if (snap.hasError) {
                    return Text(
                      friendlyError(snap.error!),
                      style: const TextStyle(color: Colors.red),
                    );
                  }
                  final list = snap.data ?? const [];
                  if (list.isEmpty) {
                    return const Text(
                      'No advances yet',
                      style: TextStyle(color: Color(0xFF8A8FA3)),
                    );
                  }
                  return Column(
                    children: [
                      for (final a in list) _AdvanceHistoryRow(entry: a),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Close'),
        ),
        if (widget.canPay)
          ElevatedButton(
            onPressed: canPayNow && !_saving
                ? () => Navigator.pop(context, true)
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.lightPrimary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Pay Salary'),
          ),
      ],
    );
  }
}

class _AdvanceHistoryRow extends StatelessWidget {
  final SalaryAdvanceEntry entry;
  const _AdvanceHistoryRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final a = entry;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8FC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _rs(a.amount),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${dfmt.fmtDateOnly(a.createdAt)} · '
                  '${a.paidByHeadOffice ? 'Head office' : 'Branch'}'
                  '${(a.note ?? '').isEmpty ? '' : '\n${a.note}'}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF8A8FA3),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color:
                  (a.settled
                          ? const Color(0xFF22A06B)
                          : const Color(0xFFE56A00))
                      .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              a.settled ? 'Deducted' : 'Pending',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: a.settled
                    ? const Color(0xFF22A06B)
                    : const Color(0xFFE56A00),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
