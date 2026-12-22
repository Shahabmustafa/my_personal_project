import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/widget/app_dropdown_style.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:safishoe_app/core/widget/qty_stepper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../head_office_purchase/data/models/warehouse_stock_model.dart';
import '../../data/models/ho_assign_stock_model.dart';
import '../providers/ho_assign_stock_provider.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import 'package:safishoe_app/core/widget/error_view.dart';

/// Ek hi searchable "Article" dropdown — har entry ek exact stock variant
/// (color/size/category/type ke sath) hai, is liye alag Size/Color/
/// Category/Type dropdowns ki zaroorat nahi.
class HoAssignProductSelector extends ConsumerStatefulWidget {
  const HoAssignProductSelector({super.key});

  @override
  ConsumerState<HoAssignProductSelector> createState() =>
      _HoAssignProductSelectorState();
}

class _HoAssignProductSelectorState
    extends ConsumerState<HoAssignProductSelector> {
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
        .read(hoAssignStockRepositoryProvider)
        .getStockByBarcode(barcode);
    if (!mounted) return;
    setState(() {
      _barcodeNotFound = stock == null;
      _selectedStock = stock;
    });
  }

  void _addToCart() {
    final stock = _selectedStock;
    if (stock == null) return;

    final rawQty = int.tryParse(_qtyCtrl.text) ?? 1;
    final safeQty = rawQty.clamp(1, stock.quantity > 0 ? stock.quantity : 1);

    final error = ref
        .read(hoAssignStockProvider.notifier)
        .addCartItem(stock, quantity: safeQty);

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
    final stockAsync = ref.watch(hoAssignStockListProvider);
    final branchesAsync = ref.watch(hoAssignBranchesProvider);
    final assignState = ref.watch(hoAssignStockProvider);
    const primary = AppColors.lightPrimary;
    final isMobile = Responsive(context).isMobile;

    return stockAsync.when(
      // Realtime reload par purani list dikhti rahe — spinner/focus loss nahi.
      skipLoadingOnReload: true,
      loading: () =>
          const AppLoading(),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(hoAssignStockListProvider),
      ),
      data: (allStock) {
        // Taza list se selected article — purchase/return/assign ke baad qty purani na rahe.
        final sel = _selectedStock;
        final stock = _selectedStock = sel == null
            ? null
            : allStock.firstWhere((s) => s.id == sel.id, orElse: () => sel);
        final totalQty = stock?.quantity ?? 0;
        final salePrice = stock?.salePrice ?? 0.0;
        final purchasePrice = stock?.purchasePrice ?? 0.0;
        final discountPct = stock?.discountPct ?? 0.0;

        final branchDropdown = _Labeled(
          'Branch *',
          branchesAsync.when(
            loading: () => const SizedBox(
              height: 48,
              child: Center(child: LinearProgressIndicator()),
            ),
            error: (e, _) => ErrorView(
              error: e,
              onRetry: () => ref.invalidate(hoAssignBranchesProvider),
            ),
            data: (branches) => DropdownSearch<HoBranchModel>(
              clickProps: appDropdownClickProps,
              suffixProps: appDropdownSuffixProps,
              items: (filter, _) => branches
                  .where(
                    (b) => b.label.toLowerCase().contains(filter.toLowerCase()),
                  )
                  .toList(),
              selectedItem: assignState.selectedBranch,
              itemAsString: (b) => b.label,
              compareFn: (a, b) => a.id == b.id,
              onSelected: (b) =>
                  ref.read(hoAssignStockProvider.notifier).selectBranch(b),
              decoratorProps: DropDownDecoratorProps(
                decoration: _dropDecor('Select branch'),
              ),
              popupProps: PopupProps.menu(
                menuProps: appDropdownMenuProps,
                fit: FlexFit.loose,
                showSearchBox: true,
                constraints: const BoxConstraints(maxHeight: 260),
                searchFieldProps: const TextFieldProps(
                  cursorHeight: 16,
                  decoration: InputDecoration(
                    hintText: 'Search branch...',
                    prefixIcon: TextFieldIcon(AppIcons.search, size: 24),
                    isDense: true,
                  ),
                ),
                itemBuilder: (ctx, branch, isSelected, _) => ListTile(
                  leading: const AppIcon(
                    AppIcons.storeOutlined,
                    size: 18,
                    color: primary,
                  ),
                  title: Text(
                    branch.branchName,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: branch.city != null
                      ? Text(branch.city!, style: const TextStyle(fontSize: 11))
                      : null,
                  selected: isSelected,
                ),
              ),
            ),
          ),
        );

        final barcodeField = _Labeled(
          'Barcode',
          TextField(
            cursorHeight: 16,
            controller: _barcodeCtrl,
            focusNode: _barcodeFocus,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Scan barcode...',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: _barcodeNotFound ? Colors.red : Colors.grey.shade300,
                ),
              ),
              suffixIcon: _barcodeNotFound
                  ? const AppIcon(
                      AppIcons.errorOutline,
                      color: Colors.red,
                      size: 18,
                    )
                  : null,
            ),
            onSubmitted: (_) => _onBarcodeSubmit(allStock),
          ),
        );

        final articleDropdown = _Labeled(
          'Article',
          DropdownSearch<WarehouseStockModel>(
            clickProps: appDropdownClickProps,
            suffixProps: appDropdownSuffixProps,
            items: (f, _) => ref
                .read(hoAssignStockRepositoryProvider)
                .getHeadOfficeStock(search: f),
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
              decoration: _dropDecor('Select article'),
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
                  prefixIcon: TextFieldIcon(AppIcons.search, size: 24),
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
                      color: s.quantity > 0
                          ? Colors.green.shade700
                          : Colors.red,
                    ),
                  ),
                );
              },
            ),
          ),
        );

        final ministatsWrap = Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FB),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Wrap(
            spacing: 32,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              _MiniStat(
                label: 'Head Office Stock',
                value: stock != null ? '$totalQty pairs' : '—',
                color: totalQty > 0
                    ? Colors.green.shade700
                    : Colors.red.shade700,
              ),
              _MiniStat(
                label: 'Purchase Price',
                value: stock != null
                    ? 'PKR ${purchasePrice.toStringAsFixed(0)}'
                    : '—',
                color: Colors.blueGrey.shade700,
              ),
              _MiniStat(
                label: 'Sale Price',
                value: stock != null
                    ? 'PKR ${salePrice.toStringAsFixed(0)}'
                    : '—',
                color: primary,
              ),
              _MiniStat(
                label: 'Discount',
                value: stock != null
                    ? '${discountPct.toStringAsFixed(0)}%'
                    : '—',
                color: Colors.orange.shade800,
              ),
            ],
          ),
        );

        final qtyInput = _QtyStepperInput(
          controller: _qtyCtrl,
          enabled: stock != null && totalQty > 0,
          max: totalQty,
          primaryColor: primary,
          onSubmit: (_) {
            if (_qtyFits(totalQty)) _addToCart();
          },
        );

        final addButton = SizedBox(
          height: 44,
          child: FilledButton.icon(
            icon: const AppIcon(AppIcons.addShoppingCart, size: 18),
            label: const Text('Add Product'),
            style: FilledButton.styleFrom(
              backgroundColor: primary,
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
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: isMobile
                ? [
                    // Mobile: branch, barcode, article, stats and qty/add all
                    // stack vertically instead of the desktop's side-by-side
                    // rows, which otherwise force fixed widths wider than a
                    // phone screen.
                    branchDropdown,
                    const SizedBox(height: 12),
                    barcodeField,
                    const SizedBox(height: 12),
                    articleDropdown,
                    const SizedBox(height: 12),
                    ministatsWrap,
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: qtyInput),
                        const SizedBox(width: 10),
                        Expanded(child: addButton),
                      ],
                    ),
                  ]
                : [
                    // ── Row 1: Branch + Barcode + Article ────────────────
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: branchDropdown),
                        const SizedBox(width: 10),
                        SizedBox(width: 180, child: barcodeField),
                        const SizedBox(width: 10),
                        Expanded(flex: 3, child: articleDropdown),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: ministatsWrap),
                        const SizedBox(width: 12),
                        SizedBox(width: 150, child: qtyInput),
                        const SizedBox(width: 10),
                        addButton,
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
      hintText: label,
      hintStyle: TextStyle(fontSize: 14, color: Colors.grey.shade500),
      isDense: true,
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

/// Small caption above a field so Branch / Barcode / Article line up.
class _Labeled extends StatelessWidget {
  final String label;
  final Widget child;
  const _Labeled(this.label, this.child);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade600,
        ),
      ),
      const SizedBox(height: 6),
      child,
    ],
  );
}

// ── Mini stat ─────────────────────────────────────────────────────────────

/// Compact label + value pair. Replaces the old tall bordered info boxes so
/// stock / price / discount fit on one row beside the quantity input, leaving
/// more vertical room for the cart below.
class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isEmpty = value == '—';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: isEmpty ? Colors.grey.shade400 : color,
          ),
        ),
      ],
    );
  }
}

// ── Qty Stepper Input ─────────────────────────────────────────────────────

/// Quantity picker for "how many pairs to assign". Rebuilds as the value
/// changes so the field + "max N" hint turn red when a typed value exceeds
/// stock.
class _QtyStepperInput extends StatefulWidget {
  final TextEditingController controller;
  final bool enabled;
  final int max;
  final Color primaryColor;
  final void Function(String) onSubmit;

  const _QtyStepperInput({
    required this.controller,
    required this.enabled,
    required this.max,
    required this.primaryColor,
    required this.onSubmit,
  });

  @override
  State<_QtyStepperInput> createState() => _QtyStepperInputState();
}

class _QtyStepperInputState extends State<_QtyStepperInput> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  int get _value => int.tryParse(widget.controller.text) ?? 0;
  int get _maxOr1 => widget.max < 1 ? 1 : widget.max;

  void _setValue(int v) {
    final safe = v.clamp(1, _maxOr1);
    widget.controller.text = '$safe';
    widget.controller.selection = TextSelection.collapsed(
      offset: widget.controller.text.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    final color = widget.primaryColor;
    final over = _value > widget.max;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 16,
          // Label + "max N" stepper se chauray ho sakte hain — overflow ke
          // bajaye zaroorat par thora chhota ho jaye.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Quantity to assign',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                ),
                if (enabled) ...[
                  const SizedBox(width: 6),
                  Text(
                    over ? 'only ${widget.max} in stock' : 'max ${widget.max}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: over ? Colors.red.shade600 : color,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        QtyStepperField(
          controller: widget.controller,
          enabled: enabled,
          color: color,
          max: widget.max,
          error: over,
          onSubmitted: widget.onSubmit,
          onTapOutside: () {
            if (!enabled) return;
            if (_value < 1 || _value > widget.max) _setValue(_value);
          },
        ),
      ],
    );
  }
}
