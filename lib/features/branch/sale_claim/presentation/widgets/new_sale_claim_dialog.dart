import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/constants/app_icons.dart';
import '../../../../../core/widget/app_dropdown.dart';
import '../../../../../core/widget/app_icon.dart';
import '../../../../../core/widget/text_field_icon.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';
import '../../../../superadmin/shared/current_head_office_provider.dart';
import '../../../branch_counters/presentation/branch_counter_providers.dart'
    show effectiveCounterIdProvider;
import '../../../branch_stock_inventory/data/model/branch_stock_model.dart';
import '../../../sale_invoice/presentation/provider/sale_invoice_provider.dart'
    show branchStockCacheProvider;
import '../../../shared/current_branch_provider.dart';
import '../providers/sale_claim_provider.dart';
import 'sale_claim_common.dart';
import 'package:safishoe_app/core/utils/error_text.dart';

/// Naya claim: branch stock se article chuno (invoice ki zaroorat nahi) ->
/// article ki detail + stock dikhti hai -> quantity, shoe condition, reason,
/// date -> Save par confirmation. Claim Head Office ko 'pending' jata hai aur
/// unhe notification milti hai; approve hone par customer ko naya jora milta hai.
class NewSaleClaimDialog extends ConsumerStatefulWidget {
  const NewSaleClaimDialog({super.key});

  @override
  ConsumerState<NewSaleClaimDialog> createState() => _NewSaleClaimDialogState();
}

class _NewSaleClaimDialogState extends ConsumerState<NewSaleClaimDialog> {
  static const _accent = Color(0xFFE56A00);

  final _qtyCtrl = TextEditingController(text: '1');
  final _reasonCtrl = TextEditingController();

  BranchStockModel? _stock;
  String? _shoeCondition; // 'old' | 'damaged'
  DateTime _claimDate = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  static String _stockLabel(BranchStockModel s) {
    final parts = [
      s.productName ?? 'Article',
      if ((s.colorName ?? '').isNotEmpty) s.colorName!,
      if ((s.sizeName ?? '').isNotEmpty) 'Size ${s.sizeName}',
      if (s.barcode.isNotEmpty) s.barcode,
    ];
    return '${parts.join('  •  ')}  (Stock ${s.quantity})';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _claimDate,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (picked != null) setState(() => _claimDate = picked);
  }

  Future<bool> _confirm(BranchStockModel stock, int qty) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm claim'),
        content: Text(
          'Send a claim for $qty × ${stock.productName ?? 'article'}'
          '${(stock.sizeName ?? '').isEmpty ? '' : ' (Size ${stock.sizeName})'}'
          ' to Head Office?\n\nOnce Head Office approves it, $qty pair'
          '${qty == 1 ? '' : 's'} will be deducted from this branch stock '
          'and given to the customer as a replacement.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _accent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _save() async {
    final stock = _stock;
    if (stock == null) {
      setState(() => _error = 'Select an article');
      return;
    }
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (qty < 1 || qty > stock.quantity) {
      setState(
        () => _error = 'Quantity must be between 1 and ${stock.quantity}',
      );
      return;
    }
    if (_shoeCondition == null) {
      setState(() => _error = 'Select shoe condition (Old or Damaged)');
      return;
    }
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Reason is required');
      return;
    }
    if (!await _confirm(stock, qty) || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final headOfficeId = await ref.read(headOfficeIdProvider.future);
      if (headOfficeId.isEmpty) {
        throw Exception('Head Office is not set up yet');
      }
      await ref
          .read(saleClaimRepositoryProvider)
          .createClaim(
            branchId: ref.read(currentBranchIdProvider),
            headOfficeId: headOfficeId,
            stock: stock,
            quantity: qty,
            reason: reason,
            shoeCondition: _shoeCondition!,
            claimDate: _claimDate,
            counterId: ref.read(effectiveCounterIdProvider),
            claimedBy: ref.read(authProvider).user?.id,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stockAsync = ref.watch(branchStockCacheProvider);
    final items = [
      for (final s in stockAsync.value ?? const <BranchStockModel>[])
        if (s.quantity > 0) s,
    ];
    final stock = _stock;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 740),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const AppIcon(
                    AppIcons.warningAmberOutlined,
                    color: _accent,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'New Sale Claim',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const AppIcon(AppIcons.clear, size: 18),
                    onPressed: _saving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (stockAsync.isLoading && items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: AppLoading(),
                        )
                      else
                        AppSearchDropdown<BranchStockModel>(
                          label: 'Article (branch stock)',
                          items: items,
                          selectedItem: stock,
                          itemLabel: _stockLabel,
                          isRequired: true,
                          prefixIcon: const TextFieldIcon(
                            AppIcons.inventory2Outlined,
                            size: 18,
                            color: Color(0xFF8A8FA3),
                          ),
                          onChanged: (s) => setState(() {
                            _stock = s;
                            _qtyCtrl.text = '1';
                            _error = null;
                          }),
                        ),
                      if (stock != null) ...[
                        const SizedBox(height: 12),
                        _StockSummary(stock: stock),
                        const SizedBox(height: 16),
                        const _SectionTitle('Claim details'),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                cursorHeight: 16,
                                controller: _qtyCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                decoration: _decoration('Claim Quantity *')
                                    .copyWith(
                                      helperText: 'Max ${stock.quantity}',
                                    ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 3,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: _saving ? null : _pickDate,
                                child: _ReadOnlyField(
                                  label: 'Claim Date *',
                                  value: claimFmtDate(_claimDate),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Shoe Condition *',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            for (final c in const ['old', 'damaged']) ...[
                              Expanded(
                                child: _ConditionOption(
                                  label: c == 'damaged' ? 'Damaged' : 'Old',
                                  icon: c == 'damaged'
                                      ? Icons.broken_image_outlined
                                      : Icons.history_toggle_off,
                                  selected: _shoeCondition == c,
                                  onTap: () => setState(() {
                                    _shoeCondition = c;
                                    _error = null;
                                  }),
                                ),
                              ),
                              if (c == 'old') const SizedBox(width: 12),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          cursorHeight: 16,
                          controller: _reasonCtrl,
                          minLines: 2,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: _decoration(
                            'Reason * (e.g. sole came off after 1 week)',
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: _accent),
                    onPressed: _saving || stock == null ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save'),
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

InputDecoration _decoration(String label) => InputDecoration(
  labelText: label,
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: Colors.grey.shade300),
  ),
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
  filled: true,
  fillColor: Colors.white,
);

class _ReadOnlyField extends StatelessWidget {
  final String label;
  final String value;
  const _ReadOnlyField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: _decoration(label).copyWith(fillColor: Colors.grey.shade100),
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13),
      ),
    );
  }
}

/// Chuney hue article ki detail: naam, brand/category/type, size, color,
/// barcode, available stock, sale price. (Purchase price branch ko nahi.)
class _StockSummary extends StatelessWidget {
  final BranchStockModel stock;
  const _StockSummary({required this.stock});

  @override
  Widget build(BuildContext context) {
    Widget kv(String k, String v) => Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
          Text(
            v.isEmpty ? '—' : v,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8FC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            stock.productName ?? 'Article',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: kv('Brand', stock.brandName ?? '')),
              Expanded(child: kv('Category', stock.categoryName ?? '')),
              Expanded(child: kv('Type', stock.typeName ?? '')),
              Expanded(child: kv('Size', stock.sizeName ?? '')),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: kv('Color', stock.colorName ?? '')),
              Expanded(child: kv('Barcode', stock.barcode)),
              Expanded(child: kv('Stock', '${stock.quantity} pairs')),
              Expanded(
                child: kv(
                  'Sale Price',
                  'Rs. ${stock.salePrice.toStringAsFixed(0)}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
  );
}

/// Shoe condition ka bara tap-able option (Old / Damaged).
class _ConditionOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _ConditionOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFE56A00);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF4E8) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: selected ? accent : Colors.grey),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: selected ? accent : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

