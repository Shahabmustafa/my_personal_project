import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/app_dropdown.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import '../../../head_office_purchase/presentation/providers/purchase_invoice_provider.dart'
    show purchaseCompaniesProvider;
import '../../../head_office_purchase/data/models/warehouse_stock_model.dart'
    show StockLookupItem;
import '../../../shared/current_head_office_provider.dart';
import '../../../report/presentation/widgets/report_table_shell.dart';
import '../../data/company_payment_datasource.dart';
import '../providers/company_payment_provider.dart';
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';

/// Head office ne company ko udhaar wapas diya — company ke opening balance se
/// aur head office cash in hand se minus hota hai.
class CompanyPaymentScreen extends ConsumerStatefulWidget {
  const CompanyPaymentScreen({super.key});

  @override
  ConsumerState<CompanyPaymentScreen> createState() =>
      _CompanyPaymentScreenState();
}

class _CompanyPaymentScreenState extends ConsumerState<CompanyPaymentScreen> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String? _companyId;
  bool _saving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  static String _fmt(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

  Future<void> _pay(double balance, double cash) async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    String? err;
    if (_companyId == null) {
      err = 'Select a company';
    } else if (amount <= 0) {
      err = 'Enter an amount';
    } else if (amount > balance) {
      err = 'Amount is more than the company balance (Rs. ${_fmt(balance)})';
    } else if (amount > cash) {
      err = 'Not enough cash in hand (Rs. ${_fmt(cash)})';
    }
    if (err != null) {
      _snack(err, error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(companyPaymentDatasourceProvider).pay(
            companyId: _companyId!,
            headOfficeId: ref.read(currentHeadOfficeIdProvider),
            amount: amount,
            note: _noteCtrl.text,
          );
      _amountCtrl.clear();
      _noteCtrl.clear();
      ref.invalidate(companyBalanceProvider(_companyId!));
      ref.invalidate(companyPaymentsProvider);
      ref.invalidate(headOfficeCashInHandProvider);
      _snack('Payment of Rs. ${_fmt(amount)} saved');
    } catch (e) {
      _snack(friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    error ? AppToast.error(msg) : AppToast.success(msg);
  }

  @override
  Widget build(BuildContext context) {
    final companies = ref.watch(purchaseCompaniesProvider).value ?? const [];
    final balanceAsync =
        _companyId == null ? null : ref.watch(companyBalanceProvider(_companyId!));
    final balance = balanceAsync?.value ?? 0;
    final cash = ref.watch(headOfficeCashInHandProvider).value ?? 0;
    final payments = ref.watch(companyPaymentsProvider);
    final isMobile = Responsive(context).isMobile;

    final selectedCompany = companies.where((c) => c.id == _companyId).firstOrNull;
    final companyField = AppSearchDropdown<StockLookupItem>(
      label: 'Company',
      items: companies,
      selectedItem: selectedCompany,
      itemLabel: (c) => c.label,
      onChanged: (c) => setState(() => _companyId = c?.id),
    );

    final amountField = TextField(
      controller: _amountCtrl,
      enabled: _companyId != null,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      decoration: const InputDecoration(
          labelText: 'Pay Amount', border: OutlineInputBorder()),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _pay(balance, cash),
    );

    final noteField = TextField(
      controller: _noteCtrl,
      decoration: const InputDecoration(
          labelText: 'Note (optional)', border: OutlineInputBorder()),
    );

    final payBtn = SizedBox(
      height: 48,
      child: ElevatedButton(
        onPressed: _saving ? null : () => _pay(balance, cash),
        child: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Text('Pay'),
      ),
    );

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Company Payment',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              ),
              RefreshIconButton(onRefresh: () {
                ref.invalidate(purchaseCompaniesProvider);
                ref.invalidate(companyPaymentsProvider);
                ref.invalidate(headOfficeCashInHandProvider);
                if (_companyId != null) {
                  ref.invalidate(companyBalanceProvider(_companyId!));
                }
              }),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
              'Pay a company its pending balance. The amount is deducted from '
              'the company balance and from head office cash in hand.',
              style: TextStyle(color: Color(0xFF8A8FA3), fontSize: 12)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE7E9F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isMobile) ...[
                  companyField,
                  const SizedBox(height: 12),
                  amountField,
                  const SizedBox(height: 12),
                  noteField,
                ] else
                  Row(children: [
                    Expanded(flex: 3, child: companyField),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: amountField),
                    const SizedBox(width: 12),
                    Expanded(flex: 3, child: noteField),
                  ]),
                const SizedBox(height: 14),
                Wrap(spacing: 28, runSpacing: 8, children: [
                  _info(
                      'Opening Balance',
                      _companyId == null ? '—' : 'Rs. ${_fmt(balance)}',
                      const Color(0xFFE2483D)),
                  _info('Cash in Hand', 'Rs. ${_fmt(cash)}',
                      const Color(0xFF2E7D32)),
                  if (_companyId != null)
                    _info(
                        'Balance After Payment',
                        'Rs. ${_fmt((balance - (double.tryParse(_amountCtrl.text.trim()) ?? 0)).clamp(0, double.infinity).toDouble())}',
                        AppColors.lightPrimary),
                ]),
                const SizedBox(height: 14),
                Align(alignment: Alignment.centerRight, child: payBtn),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text('Payment History',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Expanded(
            child: payments.when(
              loading: () =>
                  const AppLoading(),
              error: (e, _) => Center(child: Text(friendlyError(e))),
              data: (list) => list.isEmpty
                  ? const Center(
                      child: Text('No payments yet',
                          style: TextStyle(color: Color(0xFF8A8FA3))))
                  : isMobile
                      ? ListView.separated(
                          itemCount: list.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _PaymentTile(
                              p: list[i], fmt: _fmt, isMobile: isMobile),
                        )
                      : ReportTableShell(
                          columns: const [
                            DataColumn(label: Text('#')),
                            DataColumn(label: Text('Company')),
                            DataColumn(label: Text('Amount'), numeric: true),
                            DataColumn(
                                label: Text('Balance Before'), numeric: true),
                            DataColumn(
                                label: Text('Balance After'), numeric: true),
                            DataColumn(label: Text('Note')),
                            DataColumn(label: Text('Date')),
                          ],
                          rows: [
                            for (var i = 0; i < list.length; i++)
                              DataRow(cells: [
                                DataCell(Text('${i + 1}')),
                                DataCell(Text(
                                    list[i].companyName.isEmpty
                                        ? '—'
                                        : list[i].companyName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600))),
                                DataCell(Text('Rs. ${_fmt(list[i].amount)}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFE2483D)))),
                                DataCell(
                                    Text('Rs. ${_fmt(list[i].balanceBefore)}')),
                                DataCell(
                                    Text('Rs. ${_fmt(list[i].balanceAfter)}')),
                                DataCell(Text(
                                    (list[i].note ?? '').isEmpty
                                        ? '—'
                                        : list[i].note!,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF8A8FA3)))),
                                DataCell(Text(_PaymentTile._date(list[i].createdAt),
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF8A8FA3)))),
                              ]),
                          ],
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _info(String label, String value, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3))),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: color)),
        ],
      );
}

class _PaymentTile extends StatelessWidget {
  final CompanyPayment p;
  final String Function(double) fmt;
  final bool isMobile;
  const _PaymentTile(
      {required this.p, required this.fmt, required this.isMobile});

  static String _date(DateTime d) {
    String t(int n) => n.toString().padLeft(2, '0');
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '${t(d.day)}/${t(d.month)}/${d.year} ${t(h)}:${t(d.minute)} '
        '${d.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Row(children: [
        Expanded(
          flex: 3,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.companyName.isEmpty ? '—' : p.companyName,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(_date(p.createdAt),
                style: const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3))),
            if ((p.note ?? '').isNotEmpty)
              Text(p.note!,
                  style:
                      const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3))),
          ]),
        ),
        Expanded(
          flex: 2,
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('Rs. ${fmt(p.amount)}',
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: Color(0xFFE2483D))),
            Text('${fmt(p.balanceBefore)} → ${fmt(p.balanceAfter)}',
                style: const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3))),
          ]),
        ),
      ]),
    );
  }
}
