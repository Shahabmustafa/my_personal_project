import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_dropdown_style.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:safishoe_app/core/widget/qty_stepper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/warehouse_stock_model.dart';
import '../providers/purchase_return_provider.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import 'package:safishoe_app/core/widget/error_view.dart';

/// Ek hi searchable "Article" dropdown — har entry ek exact stock variant
/// (color/size/category/type ke sath) hai, is liye alag Size/Color/
/// Category/Type dropdowns ki zaroorat nahi.
class PurchaseReturnProductSelector extends ConsumerStatefulWidget {
  const PurchaseReturnProductSelector({super.key});

  @override
  ConsumerState<PurchaseReturnProductSelector> createState() =>
      _PurchaseReturnProductSelectorState();
}

class _PurchaseReturnProductSelectorState
    extends ConsumerState<PurchaseReturnProductSelector> {
  final _barcodeCtrl = TextEditingController();
  final _barcodeFocus = FocusNode();
  final _qtyCtrl = TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    // Qty badalte hi Add button enable/disable ho.
    _qtyCtrl.addListener(_onQtyChanged);
  }

  void _onQtyChanged() {
    if (mounted) setState(() {});
  }

  /// Add tabhi jab 1..stock ke beech ho — stock se zyada par button off.
  bool _qtyFits(int max) {
    final q = int.tryParse(_qtyCtrl.text) ?? 0;
    return q >= 1 && q <= max;
  }

  WarehouseStockModel? _selectedStock;
  bool _barcodeNotFound = false;

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    _barcodeFocus.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  String _variantLine(WarehouseStockModel s) {
    final parts = [
      if ((s.colorName ?? '').isNotEmpty) s.colorName!,
      if ((s.sizeName ?? '').isNotEmpty) 'Size ${s.sizeName!}',
      if ((s.categoryName ?? '').isNotEmpty) s.categoryName!,
      if ((s.typeName ?? '').isNotEmpty) s.typeName!,
    ];
    return parts.join(' • ');
  }

  Future<void> _onBarcodeSubmit(List<WarehouseStockModel> allStock) async {
    final barcode = _barcodeCtrl.text.trim();
    if (barcode.isEmpty) return;
    final stock = await ref
        .read(purchaseReturnRepositoryProvider)
        .getStockByBarcode(barcode);
    if (!mounted) return;
    setState(() {
      _barcodeNotFound = stock == null;
      _selectedStock = stock;
    });
  }

  void _addToCart() {
    if (_selectedStock == null) return;
    final qty = int.tryParse(_qtyCtrl.text) ?? 1;
    ref
        .read(purchaseReturnProvider.notifier)
        .addCartItem(_selectedStock!, quantity: qty > 0 ? qty : 1);
    _barcodeCtrl.clear();
    _qtyCtrl.text = '1';
    setState(() {
      _selectedStock = null;
      _barcodeNotFound = false;
    });
    _barcodeFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final stockAsync = ref.watch(returnWarehouseStockProvider);
    final companiesAsync = ref.watch(returnCompaniesProvider);
    final returnState = ref.watch(purchaseReturnProvider);

    return stockAsync.when(
      // Realtime reload par purani list dikhti rahe — spinner/focus loss nahi.
      skipLoadingOnReload: true,
      loading: () => const AppLoading(),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(returnWarehouseStockProvider)),
      data: (allStock) {
        // Taza list se selected article — purchase/return/assign ke baad qty purani na rahe.
        final sel = _selectedStock;
        final stock = _selectedStock = sel == null
            ? null
            : allStock.firstWhere((s) => s.id == sel.id, orElse: () => sel);
        final totalQty = stock?.quantity ?? 0;
        final purchasePrice = stock?.purchasePrice ?? 0.0;
        final isMobile = Responsive(context).isMobile;

        final companyDropdown = companiesAsync.when(
          loading: () => const SizedBox(
              height: 48, child: Center(child: LinearProgressIndicator())),
          error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(returnCompaniesProvider)),
          data: (companies) => DropdownSearch<StockLookupItem>(
            clickProps: appDropdownClickProps,
            suffixProps: appDropdownSuffixProps,
            items: (filter, _) => companies
                .where((c) =>
                    c.label.toLowerCase().contains(filter.toLowerCase()))
                .toList(),
            selectedItem: returnState.selectedCompany,
            itemAsString: (c) => c.label,
            compareFn: (a, b) => a.id == b.id,
            onSelected: (c) =>
                ref.read(purchaseReturnProvider.notifier).selectCompany(c),
            decoratorProps: DropDownDecoratorProps(
              decoration: _dropDecor('Company *'),
            ),
            popupProps: PopupProps.menu(
              menuProps: appDropdownMenuProps,
              fit: FlexFit.loose,
              showSearchBox: true,
              constraints: const BoxConstraints(maxHeight: 260),
              searchFieldProps: const TextFieldProps(cursorHeight: 16, 
                decoration: InputDecoration(
                  hintText: 'Search company...',
                  prefixIcon: TextFieldIcon(AppIcons.search, size: 24),
                  isDense: true,
                ),
              ),
            ),
          ),
        );

        final barcodeField = TextField(cursorHeight: 16, 
          controller: _barcodeCtrl,
          focusNode: _barcodeFocus,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Bar Code',
            hintText: 'Scan barcode...',
            prefixIcon: const TextFieldIcon(AppIcons.qrCodeScanner, size: 24),
            errorText: _barcodeNotFound ? 'Not found' : null,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.orange.shade200),
            ),
            contentPadding:
                const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          ),
          onSubmitted: (_) => _onBarcodeSubmit(allStock),
        );

        final articleDropdown = DropdownSearch<WarehouseStockModel>(
          clickProps: appDropdownClickProps,
          suffixProps: appDropdownSuffixProps,
          items: (f, _) =>
              ref.read(purchaseReturnRepositoryProvider).getWarehouseStock(search: f),
          selectedItem: _selectedStock,
          itemAsString: (s) {
            final variant = _variantLine(s);
            final name = s.productName ?? s.productId;
            return variant.isEmpty ? name : '$name — $variant';
          },
          compareFn: (a, b) =>
              a.productId == b.productId &&
              a.sizeId == b.sizeId &&
              a.colorId == b.colorId &&
              a.categoryId == b.categoryId &&
              a.typeId == b.typeId,
          onSelected: (s) => setState(() {
            _selectedStock = s;
            _barcodeCtrl.clear();
            _barcodeNotFound = false;
          }),
          decoratorProps: DropDownDecoratorProps(decoration: _dropDecor('Article')),
          popupProps: PopupProps.menu(
            menuProps: appDropdownMenuProps,
            fit: FlexFit.loose,
            showSearchBox: true,
            constraints: const BoxConstraints(maxHeight: 320),
            searchFieldProps: const TextFieldProps(cursorHeight: 16, 
              decoration: InputDecoration(
                hintText: 'Search article, color, size, category...',
                prefixIcon: TextFieldIcon(AppIcons.search, size: 24),
                isDense: true,
              ),
            ),
            itemBuilder: (context, s, isSelected, isFocused) {
              final variant = _variantLine(s);
              return ListTile(
                dense: true,
                selected: isSelected,
                title: Text(s.productName ?? s.productId,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                subtitle: Text(
                  variant.isEmpty ? 'Barcode: ${s.barcode}' : '$variant  •  Barcode: ${s.barcode}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
                trailing: Text('Qty ${s.quantity}',
                    style: TextStyle(
                        fontSize: 11,
                        color: s.quantity > 0 ? Colors.green.shade700 : Colors.red)),
              );
            },
          ),
        );

        final pPriceBox = _InfoBox(
          label: 'P.Price',
          value: stock != null ? purchasePrice.toStringAsFixed(0) : null,
          valueColor: Colors.purple.shade600,
        );
        final tQtyBox = _InfoBox(
          label: 'T.Quantity',
          value: stock != null ? '$totalQty' : null,
          valueColor:
              (stock != null && totalQty == 0) ? Colors.red : Colors.green.shade700,
        );
        final qtyStepper = _QtyStepperInput(
          controller: _qtyCtrl,
          max: totalQty,
          enabled: stock != null,
          primaryColor: Colors.orange.shade700,
          onSubmit: (_) {
            if (_qtyFits(totalQty)) _addToCart();
          },
        );
        final addButton = FilledButton.icon(
          icon: const AppIcon(AppIcons.keyboardReturn, size: 18),
          label: const Text('Add Return'),
          style: FilledButton.styleFrom(
            backgroundColor: Colors.orange.shade700,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 0),
          ),
          onPressed: (stock != null && totalQty > 0 && _qtyFits(totalQty))
                        ? _addToCart
                        : null,
        );

        return Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.orange.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── ROW 1: Company | Barcode | Article ──────────────────────
              isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        companyDropdown,
                        const SizedBox(height: 10),
                        barcodeField,
                        const SizedBox(height: 10),
                        articleDropdown,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 2, child: companyDropdown),
                        const SizedBox(width: 10),
                        Expanded(flex: 2, child: barcodeField),
                        const SizedBox(width: 10),
                        Expanded(flex: 3, child: articleDropdown),
                      ],
                    ),

              const SizedBox(height: 10),

              // ── ROW 2: P.Price | T.Qty | Qty | Add ──
              isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(child: pPriceBox),
                            const SizedBox(width: 10),
                            Expanded(child: tQtyBox),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            qtyStepper,
                            const SizedBox(width: 10),
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: addButton,
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(flex: 2, child: pPriceBox),
                        const SizedBox(width: 10),
                        Expanded(flex: 2, child: tQtyBox),
                        const SizedBox(width: 10),
                        qtyStepper,
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 48,
                          child: addButton,
                        ),
                      ],
                    ),
            ],
          ),
        );
      },
    );
  }

  InputDecoration _dropDecor(String label, {bool enabled = true}) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: enabled ? Colors.orange.shade200 : Colors.grey.shade200),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      filled: !enabled,
      fillColor: Colors.grey.shade50,
    );
  }
}

class _InfoBox extends StatelessWidget {
  final String label;
  final String? value;
  final Color? valueColor;

  const _InfoBox({required this.label, this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final isEmpty = value == null || value!.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Text(
            isEmpty ? '—' : value!,
            style: TextStyle(
              fontSize: 13,
              fontWeight: (!isEmpty && valueColor != null) ? FontWeight.w600 : FontWeight.normal,
              color: isEmpty ? Colors.grey.shade400 : (valueColor ?? Colors.black87),
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _QtyStepperInput extends StatelessWidget {
  final TextEditingController controller;
  final bool enabled;
  final Color primaryColor;
  final void Function(String) onSubmit;
  final int? max;

  const _QtyStepperInput({
    required this.controller,
    required this.enabled,
    required this.primaryColor,
    required this.onSubmit,
    this.max,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Quantity', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
        const SizedBox(height: 4),
        SizedBox(
          width: 132,
          child: QtyStepperField(
            controller: controller,
            enabled: enabled,
            color: primaryColor,
            height: 48,
            max: max,
            onSubmitted: onSubmit,
          ),
        ),
      ],
    );
  }
}
