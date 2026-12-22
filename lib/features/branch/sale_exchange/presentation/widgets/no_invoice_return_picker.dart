import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import 'package:safishoe_app/core/widget/keyboard_dropdown.dart';
import 'package:safishoe_app/core/widget/qty_stepper.dart';
import '../../../branch_stock_inventory/data/model/branch_stock_model.dart';
import '../../../sale_invoice/presentation/provider/sale_invoice_provider.dart'
    show branchStockCacheProvider;
import '../provider/sale_exchange_provider.dart';

const _red = Color(0xFFE2483D);

/// Bina invoice exchange: customer jo item wapas de raha hai usay branch stock
/// ke variant (article / size / color) se chuno. Sale selector ki tarah sirf
/// "stock > 0" nahi — wapsi wali item ka stock 0 bhi ho sakta hai.
class NoInvoiceReturnPicker extends ConsumerStatefulWidget {
  const NoInvoiceReturnPicker({super.key});

  @override
  ConsumerState<NoInvoiceReturnPicker> createState() =>
      _NoInvoiceReturnPickerState();
}

class _NoInvoiceReturnPickerState extends ConsumerState<NoInvoiceReturnPicker> {
  final _qtyCtrl = TextEditingController(text: '1');
  BranchStockModel? _selected;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  String _variant(BranchStockModel s) => [
    if ((s.colorName ?? '').isNotEmpty) s.colorName!,
    if ((s.sizeName ?? '').isNotEmpty) 'Size ${s.sizeName!}',
    if ((s.categoryName ?? '').isNotEmpty) s.categoryName!,
    if ((s.typeName ?? '').isNotEmpty) s.typeName!,
  ].join(' • ');

  List<BranchStockModel> _filter(List<BranchStockModel> all, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all.where((s) {
      final hay = [
        s.productName ?? '',
        s.colorName ?? '',
        s.sizeName ?? '',
        s.categoryName ?? '',
        s.typeName ?? '',
        s.barcode,
      ].join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  void _add() {
    final s = _selected;
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (s == null) {
      AppToast.warning('Select the article the customer is returning');
      return;
    }
    if (qty <= 0) {
      AppToast.warning('Enter a valid quantity');
      return;
    }
    ref.read(saleExchangeProvider.notifier).addManualReturnItem(s, quantity: qty);
    setState(() {
      _selected = null;
      _qtyCtrl.text = '1';
    });
  }

  @override
  Widget build(BuildContext context) {
    final stockAsync = ref.watch(branchStockCacheProvider);
    return stockAsync.when(
      skipLoadingOnReload: true,
      loading: () =>
          const AppLoading(),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(branchStockCacheProvider),
      ),
      data: (all) {
        InputDecoration decor(String label) => InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 14,
          ),
        );

        final dropdown = KeyboardDropdown<BranchStockModel>(
          filter: (f) => _filter(all, f),
          selectedItem: _selected,
          itemAsString: (s) {
            final v = _variant(s);
            final n = s.productName ?? s.productId;
            return v.isEmpty ? n : '$n — $v';
          },
          compareFn: (a, b) => a.id == b.id,
          onSelected: (s) => setState(() => _selected = s),
          decoration: decor('Returned article'),
          maxHeight: 320,
          searchHint: 'Search article, color, size, barcode...',
          itemBuilder: (context, s, isSelected) => ListTile(
            dense: true,
            selected: isSelected,
            title: Text(
              s.productName ?? s.productId,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            subtitle: Text(
              '${_variant(s)}  •  Barcode: ${s.barcode}',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            trailing: Text(
              'Rs ${s.salePrice.toStringAsFixed(0)}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
        );

        final sel = _selected;
        final canAdd = sel != null;

        // Chuni hui item ki qeemat (wapsi ki hadd) — sale selector ke
        // "In Stock" box jaisa.
        final priceInfo = InputDecorator(
          decoration: decor('Max Price').copyWith(
            filled: true,
            fillColor: Colors.grey.shade50,
          ),
          child: Text(
            sel == null ? '—' : 'Rs ${sel.salePrice.toStringAsFixed(0)}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: sel == null ? Colors.grey : Colors.black87,
            ),
          ),
        );

        final qty = QtyStepperField(
          controller: _qtyCtrl,
          color: _red,
          enabled: canAdd,
          max: 9999,
          height: 48,
          onSubmitted: (_) => _add(),
        );

        final addButton = SizedBox(
          height: 48,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _red,
              disabledBackgroundColor: Colors.grey.shade200,
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            onPressed: canAdd ? _add : null,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Returned Item'),
          ),
        );

        final isMobile = Responsive(context).isMobile;

        return Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isMobile) ...[
                dropdown,
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: priceInfo),
                    const SizedBox(width: 10),
                    SizedBox(width: 130, child: qty),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: addButton),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Chota dropdown — poori chaurai nahi leta.
                    SizedBox(width: 480, child: dropdown),
                    const SizedBox(width: 10),
                    SizedBox(width: 120, child: priceInfo),
                    const SizedBox(width: 10),
                    SizedBox(width: 130, child: qty),
                    const SizedBox(width: 10),
                    addButton,
                  ],
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 14,
                    color: Colors.grey.shade500,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'No invoice: return price can be lowered below but never '
                      'above the article price. Returned stock is added back.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
