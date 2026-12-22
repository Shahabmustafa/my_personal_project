import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/widget/app_dropdown_style.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import 'package:safishoe_app/core/widget/qty_stepper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../branch_stock_inventory/data/model/branch_stock_model.dart';
import '../../../sale_invoice/presentation/provider/sale_invoice_provider.dart'
    show branchStockCacheProvider;
import '../providers/branch_transfer_provider.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/widget/error_view.dart';

/// Ek hi searchable "Article" dropdown — har entry ek exact stock variant
/// (color/size/category/type ke sath) hai, is liye alag Size/Color/
/// Category/Type dropdowns ki zaroorat nahi.
class BranchTransferProductSelector extends ConsumerStatefulWidget {
  const BranchTransferProductSelector({super.key});

  @override
  ConsumerState<BranchTransferProductSelector> createState() =>
      _BranchTransferProductSelectorState();
}

class _BranchTransferProductSelectorState
    extends ConsumerState<BranchTransferProductSelector> {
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

  BranchStockModel? _selectedStock;
  bool _barcodeNotFound = false;

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    _barcodeFocus.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  List<BranchStockModel> _filterStock(
    List<BranchStockModel> all,
    String query,
  ) {
    final inStock = all.where((s) => s.quantity > 0);
    if (query.trim().isEmpty) return inStock.toList();
    final q = query.toLowerCase();
    return inStock.where((s) {
      final haystack = [
        s.productName ?? '',
        s.colorName ?? '',
        s.sizeName ?? '',
        s.categoryName ?? '',
        s.typeName ?? '',
        s.barcode,
      ].join(' ').toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  String _variantLine(BranchStockModel s) {
    final parts = [
      if ((s.colorName ?? '').isNotEmpty) s.colorName!,
      if ((s.sizeName ?? '').isNotEmpty) 'Size ${s.sizeName!}',
      if ((s.categoryName ?? '').isNotEmpty) s.categoryName!,
      if ((s.typeName ?? '').isNotEmpty) s.typeName!,
    ];
    return parts.join(' • ');
  }

  void _onBarcodeSubmit(List<BranchStockModel> allStock) {
    final barcode = _barcodeCtrl.text.trim();
    if (barcode.isEmpty) return;
    try {
      final stock = allStock.firstWhere((s) => s.barcode == barcode);
      setState(() {
        _barcodeNotFound = false;
        _selectedStock = stock;
      });
    } catch (_) {
      setState(() {
        _barcodeNotFound = true;
        _selectedStock = null;
      });
    }
  }

  void _addToCart() {
    final stock = _selectedStock;
    if (stock == null) return;
    final requested = int.tryParse(_qtyCtrl.text) ?? 1;

    if (stock.quantity <= 0) {
      AppToast.warning('${stock.productName ?? 'Item'} is out of stock');
      return;
    }

    final error = ref
        .read(branchTransferProvider.notifier)
        .addCartItem(stock, quantity: requested > 0 ? requested : 1);

    if (error != null) {
      AppToast.error(error);
      return;
    }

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
    final stockAsync = ref.watch(branchStockCacheProvider);
    const primary = AppColors.lightPrimary;

    return stockAsync.when(
      // Realtime reload par purani list dikhti rahe — spinner/focus loss nahi.
      skipLoadingOnReload: true,
      loading: () =>
          const AppLoading(),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(branchStockCacheProvider),
      ),
      data: (allStock) {
        // Taza list se selected article — sale/return ke baad qty purani na rahe.
        final sel = _selectedStock;
        final stock = _selectedStock = sel == null
            ? null
            : allStock.firstWhere((s) => s.id == sel.id, orElse: () => sel);
        final totalQty = stock?.quantity ?? 0;
        final salePrice = stock?.salePrice ?? 0.0;

        final isMobile = Responsive(context).isMobile;

        final barcodeField = TextField(
          cursorHeight: 16,
          controller: _barcodeCtrl,
          focusNode: _barcodeFocus,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Bar Code',
            hintText: 'Scan barcode...',
            prefixIcon: const TextFieldIcon(AppIcons.qrCodeScanner, size: 18),
            errorText: _barcodeNotFound ? 'Not found' : null,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            contentPadding: const EdgeInsets.symmetric(
              vertical: 14,
              horizontal: 12,
            ),
          ),
          onSubmitted: (_) => _onBarcodeSubmit(allStock),
        );

        final articleField = DropdownSearch<BranchStockModel>(
          clickProps: appDropdownClickProps,
          suffixProps: appDropdownSuffixProps,
          items: (f, _) => _filterStock(allStock, f),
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
          decoratorProps: DropDownDecoratorProps(
            decoration: _dropDecor('Article'),
          ),
          popupProps: PopupProps.menu(
            menuProps: appDropdownMenuProps,
            fit: FlexFit.loose,
            showSearchBox: true,
            constraints: const BoxConstraints(maxHeight: 320),
            searchFieldProps: const TextFieldProps(
              cursorHeight: 16,
              decoration: InputDecoration(
                hintText: 'Search article, color, size, category...',
                prefixIcon: TextFieldIcon(AppIcons.search, size: 18),
                isDense: true,
              ),
            ),
            itemBuilder: (context, s, isSelected, isFocused) {
              final variant = _variantLine(s);
              return ListTile(
                dense: true,
                selected: isSelected,
                title: Text(
                  s.productName ?? s.productId,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  variant.isEmpty
                      ? 'Barcode: ${s.barcode}'
                      : '$variant  •  Barcode: ${s.barcode}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
                trailing: Text(
                  'Qty ${s.quantity}',
                  style: TextStyle(
                    fontSize: 11,
                    color: s.quantity > 0 ? Colors.green.shade700 : Colors.red,
                  ),
                ),
              );
            },
          ),
        );

        final priceInfo = _InfoBox(
          label: 'S.Price',
          value: stock != null ? salePrice.toStringAsFixed(0) : null,
        );
        final stockInfo = _InfoBox(
          label: 'In Stock',
          value: stock != null ? '$totalQty' : null,
          valueColor: (stock != null && totalQty == 0)
              ? Colors.red
              : Colors.green.shade700,
        );

        final qtyField = _QtyStepperInput(
          controller: _qtyCtrl,
          max: totalQty,
          enabled: stock != null && totalQty > 0,
          primaryColor: primary,
          onSubmit: (_) {
            if (_qtyFits(totalQty)) _addToCart();
          },
        );

        final addButton = SizedBox(
          height: 48,
          child: FilledButton.icon(
            icon: const AppIcon(AppIcons.addShoppingCart, size: 18),
            label: const Text('Add Product'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF43A047),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 0),
            ),
            onPressed: (stock != null && totalQty > 0 && _qtyFits(totalQty))
                ? _addToCart
                : null,
          ),
        );

        return Container(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 12 : 16,
            14,
            isMobile ? 12 : 16,
            14,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    barcodeField,
                    const SizedBox(height: 10),
                    articleField,
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: priceInfo),
                        const SizedBox(width: 10),
                        Expanded(child: stockInfo),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        qtyField,
                        const SizedBox(width: 10),
                        Expanded(child: addButton),
                      ],
                    ),
                  ],
                )
              : Row(
                  // Ek hi row: Barcode | Article | S.Price | In Stock | Qty | Add
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: barcodeField),
                    const SizedBox(width: 10),
                    Expanded(flex: 5, child: articleField),
                    const SizedBox(width: 10),
                    SizedBox(width: 100, child: priceInfo),
                    const SizedBox(width: 10),
                    SizedBox(width: 100, child: stockInfo),
                    const SizedBox(width: 10),
                    _QtyStepperInput(
                      controller: _qtyCtrl,
                      max: totalQty,
                      enabled: stock != null && totalQty > 0,
                      primaryColor: primary,
                      showLabel: false,
                      onSubmit: (_) {
                        if (_qtyFits(totalQty)) _addToCart();
                      },
                    ),
                    const SizedBox(width: 10),
                    addButton,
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
        borderSide: BorderSide(
          color: enabled ? Colors.grey.shade300 : Colors.grey.shade200,
        ),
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
    // Barcode / Article fields jaisi floating-label read-only box.
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
      ),
      child: Text(
        isEmpty ? '—' : value!,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: (!isEmpty && valueColor != null)
              ? FontWeight.w700
              : FontWeight.w500,
          color: isEmpty
              ? Colors.grey.shade400
              : (valueColor ?? Colors.black87),
        ),
      ),
    );
  }
}

class _QtyStepperInput extends StatelessWidget {
  final TextEditingController controller;
  final bool enabled;
  final Color primaryColor;
  final void Function(String) onSubmit;
  final int? max;

  /// false: label nahi (desktop ek-row layout mein baqi fields ke saath align).
  final bool showLabel;

  const _QtyStepperInput({
    required this.controller,
    required this.enabled,
    required this.primaryColor,
    required this.onSubmit,
    this.max,
    this.showLabel = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLabel) ...[
          Text(
            'Quantity',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
          ),
          const SizedBox(height: 4),
        ],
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
