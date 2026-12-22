import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_dropdown_style.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../branch_stock_inventory/data/model/branch_stock_model.dart';
import '../../../sale_invoice/presentation/provider/sale_invoice_provider.dart'
    show branchStockCacheProvider;
import '../provider/sale_return_provider.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/widget/error_view.dart';

/// Sale Invoice ke [SaleProductSelector] jaisa hi — ek hi searchable
/// "Article" dropdown, har entry ek exact stock variant (color/size/
/// category/type ke sath). Return ke liye: koi stock-quantity cap nahi
/// (jitni bhi qty return karni ho utni allowed hai) aur qty>0 filter nahi
/// (0-stock SKU bhi return ho sakti hai).
class SaleReturnProductSelector extends ConsumerStatefulWidget {
  const SaleReturnProductSelector({super.key});

  @override
  ConsumerState<SaleReturnProductSelector> createState() =>
      _SaleReturnProductSelectorState();
}

class _SaleReturnProductSelectorState
    extends ConsumerState<SaleReturnProductSelector> {
  final _barcodeCtrl = TextEditingController();
  final _barcodeFocus = FocusNode();
  final _qtyCtrl = TextEditingController(text: '1');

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
    if (query.trim().isEmpty) return all;
    final q = query.toLowerCase();
    return all.where((s) {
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

    ref
        .read(saleReturnProvider.notifier)
        .addCartItem(stock, quantity: requested > 0 ? requested : 1);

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
    final primary =
        Colors.red.shade600; // return = red accent, sale = theme primary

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
        final currentQty = stock?.quantity ?? 0;

        final isMobile = Responsive(context).isMobile;

        final field0 = TextField(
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

        final field1 = DropdownSearch<BranchStockModel>(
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

        final info0 = _InfoBox(
          label: 'Current Stock',
          value: stock != null ? '$currentQty' : null,
          valueColor: Colors.grey.shade700,
        );

        final qtyField = _QtyStepperInput(
          controller: _qtyCtrl,
          enabled: stock != null,
          primaryColor: primary,
          onSubmit: (_) => _addToCart(),
        );

        final btn0 = SizedBox(
          height: 48,
          child: FilledButton.icon(
            icon: const AppIcon(AppIcons.assignmentReturnOutlined, size: 18),
            label: const Text('Add to Return'),
            style: FilledButton.styleFrom(
              backgroundColor: primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 0),
            ),
            onPressed: stock != null ? _addToCart : null,
          ),
        );

        return Container(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 12 : 16,
            8,
            isMobile ? 12 : 16,
            8,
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
                    field0,
                    const SizedBox(height: 10),
                    field1,
                    const SizedBox(height: 10),
                    info0,
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        qtyField,
                        const SizedBox(width: 10),
                        Expanded(child: btn0),
                      ],
                    ),
                  ],
                )
              : Row(
                  // Sab boxes ek hi top line par (floating labels, 48px).
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: field0),
                    const SizedBox(width: 10),
                    Expanded(flex: 5, child: field1),
                    const SizedBox(width: 10),
                    SizedBox(width: 130, child: info0),
                    const SizedBox(width: 10),
                    _QtyStepperInput(
                      controller: _qtyCtrl,
                      enabled: stock != null,
                      primaryColor: primary,
                      showLabel: false,
                      onSubmit: (_) => _addToCart(),
                    ),
                    const SizedBox(width: 10),
                    btn0,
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

  /// false: label nahi (desktop row mein baqi fields ke saath align).
  final bool showLabel;

  const _QtyStepperInput({
    required this.controller,
    required this.enabled,
    required this.primaryColor,
    required this.onSubmit,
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
          width: 64,
          height: 48,
          child: TextField(
            cursorHeight: 16,
            controller: controller,
            enabled: enabled,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: enabled ? primaryColor : Colors.grey.shade400,
            ),
            decoration: InputDecoration(
              isDense: true,
              filled: !enabled,
              fillColor: Colors.grey.shade50,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: primaryColor.withValues(alpha: 0.5),
                ),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey.shade200),
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
            ),
            onSubmitted: onSubmit,
          ),
        ),
      ],
    );
  }
}
