import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/widget/app_dropdown_style.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/widget/app_dropdown.dart';
import 'package:safishoe_app/features/catalog/stock_lookup/stock_lookup_provider.dart'
    show
        StockLookupItem,
        stockProductsProvider,
        stockSizesProvider,
        stockBrandsProvider,
        stockCompaniesProvider,
        stockColorsProvider,
        stockCategoriesProvider,
        stockTypesProvider;
import '../../data/model/stock_inventory_model.dart';
import '../providers/stock_inventory_provider.dart';
import 'package:safishoe_app/features/superadmin/head_office_purchase/presentation/providers/purchase_invoice_provider.dart'
    show warehouseStockCacheProvider, purchaseInvoiceProvider;
import 'package:safishoe_app/features/superadmin/head_office_purchase/presentation/providers/purchase_return_provider.dart'
    show returnWarehouseStockProvider;
import 'package:safishoe_app/features/superadmin/head_office_assign_stock/presentation/providers/ho_assign_stock_provider.dart'
    show hoAssignStockListProvider;

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/features/catalog/size/data/model/size_group_model.dart';
import 'package:safishoe_app/features/catalog/size/presentation/providers/size_group_provider.dart';
import 'package:safishoe_app/core/utils/error_text.dart';

/// Result when the dialog is opened from the Purchase Invoice screen
/// (`forPurchase: true`): the entries just created, with the quantity the
/// user typed — the invoice cart adds them so stock is not re-selected.
class PurchaseStockAdded {
  final StockLookupItem? company;
  final List<({String barcode, int qty})> items;
  const PurchaseStockAdded({required this.company, required this.items});
}

class AddStockInventoryDialog extends ConsumerStatefulWidget {
  /// From the Purchase Invoice: entries are created with quantity 0 (the
  /// invoice adds the quantity on save — no double count) and returned as
  /// [PurchaseStockAdded] so they go straight into the cart.
  final bool forPurchase;
  const AddStockInventoryDialog({super.key, this.forPurchase = false});

  @override
  ConsumerState<AddStockInventoryDialog> createState() =>
      _AddStockInventoryDialogState();
}

class _AddStockInventoryDialogState
    extends ConsumerState<AddStockInventoryDialog> {
  StockLookupItem? _product;
  StockLookupItem? _brand;
  StockLookupItem? _company;
  final _discountCtrl = TextEditingController(text: '0');

  // Size grid: null group = all sizes. Qty per size id; blank = skip, 0 or more = add.
  String? _groupId;
  final Map<String, TextEditingController> _qtyCtrls = {};
  final _fillAllCtrl = TextEditingController();

  StockLookupItem? _color;
  StockLookupItem? _category;
  StockLookupItem? _type;

  List<_StockRow> _previewRows = [];
  bool _previewed = false;
  bool _saving = false;

  final _scrollCtrl = ScrollController();
  final _previewKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.forPurchase) {
      // Same company as the invoice, unless changed here.
      final c = ref.read(purchaseInvoiceProvider).selectedCompany;
      if (c != null) _company = StockLookupItem(id: c.id, label: c.label);
    }
  }

  String? _productError;
  String? _brandError;
  String? _sizesError;
  String? _colorsError;
  String? _categoriesError;
  String? _typesError;

  @override
  void dispose() {
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    _fillAllCtrl.dispose();
    _discountCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  String _generateBarcode(int index) {
    final rng = Random();
    final digits = List.generate(12, (_) => rng.nextInt(10));
    final idx = index % 10000;
    digits[8] = idx ~/ 1000;
    digits[9] = (idx ~/ 100) % 10;
    digits[10] = (idx ~/ 10) % 10;
    digits[11] = idx % 10;

    int sum = 0;
    for (int i = 0; i < 12; i++) {
      sum += digits[i] * (i.isEven ? 1 : 3);
    }
    final check = (10 - (sum % 10)) % 10;
    return digits.join() + check.toString();
  }

  TextEditingController _qtyCtrl(String sizeId) =>
      _qtyCtrls.putIfAbsent(sizeId, TextEditingController.new);

  int _qtyOf(String sizeId) =>
      int.tryParse(_qtyCtrls[sizeId]?.text.trim() ?? '') ?? 0;

  /// Is size mein kuch likha hai (0 bhi)? Khali = skip, "0" = 0 qty ke sath add.
  bool _hasQty(String sizeId) =>
      int.tryParse(_qtyCtrls[sizeId]?.text.trim() ?? '') != null;

  /// Sizes shown in the grid — the chosen group's, or all — in size order.
  List<StockLookupItem> _gridSizes(
    List<StockLookupItem> allSizes,
    List<SizeGroupModel> groups,
  ) {
    final group = groups.where((g) => g.id == _groupId).firstOrNull;
    final sizes = group == null
        ? [...allSizes]
        : allSizes.where((s) => group.sizeIds.contains(s.id)).toList();
    return sizes..sort((a, b) => compareSizeLabels(a.label, b.label));
  }

  List<StockLookupItem> get _visibleSizes => _gridSizes(
    ref.read(stockSizesProvider).value ?? const [],
    ref.read(sizeGroupsProvider).value ?? const [],
  );

  void _fillAll() {
    final qty = int.tryParse(_fillAllCtrl.text.trim());
    if (qty == null) return;
    setState(() {
      for (final s in _visibleSizes) {
        _qtyCtrl(s.id).text = '$qty';
      }
      _previewed = false;
    });
  }

  void _clearQty() {
    setState(() {
      for (final c in _qtyCtrls.values) {
        c.clear();
      }
      _previewed = false;
    });
  }

  bool _validate() {
    bool ok = true;
    final hasSizeError = !_visibleSizes.any((s) => _hasQty(s.id));

    setState(() {
      _productError = _product == null ? 'Required' : null;
      _brandError = _brand == null ? 'Required' : null;
      _sizesError = hasSizeError
          ? 'Enter quantity (0 or more) for at least one size'
          : null;
      _colorsError = _color == null ? 'Required' : null;
      _categoriesError = _category == null ? 'Required' : null;
      _typesError = _type == null ? 'Required' : null;
    });

    if (_productError != null ||
        _brandError != null ||
        _sizesError != null ||
        _colorsError != null ||
        _categoriesError != null ||
        _typesError != null) {
      ok = false;
    }

    return ok;
  }

  void _generatePreview() {
    if (!_validate()) {
      // Error wala field nazar aaye — details sab se upar hain.
      if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
      return;
    }
    final discount = double.tryParse(_discountCtrl.text.trim()) ?? 0;
    final rows = <_StockRow>[];
    int counter = 1;

    for (final size in _visibleSizes) {
      if (!_hasQty(size.id)) continue;
      final qty = _qtyOf(size.id);
      rows.add(
        _StockRow(
          barcode: _generateBarcode(counter),
          product: _product!,
          size: size,
          color: _color!,
          category: _category!,
          type: _type!,
          brand: _brand!,
          company: _company,
          quantity: qty,
          discount: discount,
        ),
      );
      counter++;
    }

    setState(() {
      _previewRows = rows;
      _previewed = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final preview = _previewKey.currentContext;
      if (preview != null) {
        Scrollable.ensureVisible(
          preview,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);

    final stocks = _previewRows
        .map(
          (row) => StockInventoryModel(
            id: '',
            barcode: row.barcode,
            productId: row.product.id,
            sizeId: row.size.id,
            brandId: row.brand.id,
            companyId: row.company?.id,
            colorId: row.color.id,
            categoryId: row.category.id,
            typeId: row.type.id,
            quantity: widget.forPurchase ? 0 : row.quantity,
            discount: row.discount,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        )
        .toList();

    final result = await ref
        .read(headOfficeStockActionsProvider)
        .addBatchStock(stocks);
    setState(() => _saving = false);

    if (!mounted) return;

    if (result.error != null) {
      _showSnack(friendlyError(result.error, prefix: 'Error: '), Colors.red);
      return;
    }

    ref.invalidate(headOfficeStockProvider);
    // Purchase/return/assign-stock screens cache the head-office stock list
    // in their own FutureProviders — bust them so newly added stock shows
    // in their Article dropdowns without an app restart.
    ref.invalidate(warehouseStockCacheProvider);
    ref.invalidate(returnWarehouseStockProvider);
    ref.invalidate(hoAssignStockListProvider);

    final saved = stocks.length - result.skipped.length;
    if (result.skipped.isNotEmpty) {
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Partial Success'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('✅ $saved entries added.'),
              const SizedBox(height: 8),
              Text(
                '⚠️ ${result.skipped.length} skipped (already exist):',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              ...result.skipped
                  .take(5)
                  .map(
                    (s) => Text(
                      '• $s',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
              if (result.skipped.length > 5)
                Text(
                  '...and ${result.skipped.length - 5} more',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } else {
      _showSnack('$saved stock entries added!', Colors.green);
    }
    if (!mounted) return;
    if (widget.forPurchase) {
      final qtyByBarcode = {
        for (final r in _previewRows) r.barcode: r.quantity,
      };
      Navigator.pop(
        context,
        PurchaseStockAdded(
          company: _company,
          items: [
            for (final s in result.added)
              (barcode: s.barcode, qty: qtyByBarcode[s.barcode] ?? 0),
          ],
        ),
      );
    } else {
      Navigator.pop(context);
    }
  }

  void _showSnack(String msg, Color color) {
    color == Colors.red ? AppToast.error(msg) : AppToast.success(msg);
  }

  InputDecoration _decoration(String label, {String? hint}) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: color),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      border: border(Colors.grey.shade300),
      enabledBorder: border(Colors.grey.shade300),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      filled: true,
      fillColor: Colors.white,
    );
  }

  Widget _lookup(
    String label,
    List<StockLookupItem>? items,
    StockLookupItem? selected,
    ValueChanged<StockLookupItem?> set, {
    String? error,
    bool isRequired = true,
  }) => AppSearchDropdown<StockLookupItem>(
    label: label,
    items: items ?? [],
    selectedItem: selected,
    itemLabel: (i) => i.label,
    errorText: error,
    isRequired: isRequired,
    onChanged: (v) => setState(() {
      set(v);
      _previewed = false;
    }),
  );

  /// Chori screen par 3 column, darmiyani par 2, phone par 1.
  Widget _fieldGrid(List<Widget> fields) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 12.0;
      final w = constraints.maxWidth;
      final columns = w >= 600 ? 3 : (w >= 400 ? 2 : 1);
      final width = (w - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: 14,
        children: [for (final f in fields) SizedBox(width: width, child: f)],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(stockProductsProvider);
    final sizesAsync = ref.watch(stockSizesProvider);
    final brandsAsync = ref.watch(stockBrandsProvider);
    final companiesAsync = ref.watch(stockCompaniesProvider);
    final colorsAsync = ref.watch(stockColorsProvider);
    final categoriesAsync = ref.watch(stockCategoriesProvider);
    final typesAsync = ref.watch(stockTypesProvider);
    final groupsAsync = ref.watch(sizeGroupsProvider);
    final theme = Theme.of(context);
    final groups = groupsAsync.value ?? const <SizeGroupModel>[];
    final gridSizes = _gridSizes(sizesAsync.value ?? const [], groups);
    final totalPairs = gridSizes.fold<int>(0, (sum, s) => sum + _qtyOf(s.id));
    final filledSizes = gridSizes.where((s) => _hasQty(s.id)).length;

    final isLoading = [
      productsAsync,
      sizesAsync,
      brandsAsync,
      companiesAsync,
      colorsAsync,
      categoriesAsync,
      typesAsync,
      groupsAsync,
    ].any((a) => a.isLoading);

    return Dialog(
      backgroundColor: const Color(0xFFF6F7F9),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800, maxHeight: 760),
        child: Column(
          children: [
            _DialogHeader(
              title: 'Add Stock Entry',
              subtitle: 'Choose the article, then enter quantity per size',
              onClose: () => Navigator.pop(context),
            ),
            if (isLoading)
              const Expanded(child: AppLoading())
            else
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SectionCard(
                        step: 1,
                        title: 'Article Details',
                        child: _fieldGrid([
                          _lookup(
                            'Product (Article)',
                            productsAsync.value,
                            _product,
                            (v) => _product = v,
                            error: _productError,
                          ),
                          _lookup(
                            'Brand',
                            brandsAsync.value,
                            _brand,
                            (v) => _brand = v,
                            error: _brandError,
                          ),
                          _lookup(
                            'Color',
                            colorsAsync.value,
                            _color,
                            (v) => _color = v,
                            error: _colorsError,
                          ),
                          _lookup(
                            'Category',
                            categoriesAsync.value,
                            _category,
                            (v) => _category = v,
                            error: _categoriesError,
                          ),
                          _lookup(
                            'Type',
                            typesAsync.value,
                            _type,
                            (v) => _type = v,
                            error: _typesError,
                          ),
                          _lookup(
                            'Company (optional)',
                            companiesAsync.value,
                            _company,
                            (v) => _company = v,
                            isRequired: false,
                          ),
                          TextFormField(
                            cursorHeight: 16,
                            controller: _discountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d*$'),
                              ),
                            ],
                            decoration: _decoration('Discount %'),
                            onChanged: (_) =>
                                setState(() => _previewed = false),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 14),
                      _SectionCard(
                        step: 2,
                        title: 'Sizes & Quantities',
                        hint: 'Blank sizes are skipped',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                SizedBox(
                                  width: 220,
                                  child: DropdownButtonFormField<String?>(
                                    icon: appDropdownIcon,
                                    borderRadius: BorderRadius.circular(10),
                                    focusColor: Colors.transparent,
                                    initialValue:
                                        groups.any((g) => g.id == _groupId)
                                        ? _groupId
                                        : null,
                                    isExpanded: true,
                                    decoration: _decoration('Size Group'),
                                    items: [
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('All Sizes'),
                                      ),
                                      ...groups.map(
                                        (g) => DropdownMenuItem<String?>(
                                          value: g.id,
                                          child: Text(g.name),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) => setState(() {
                                      _groupId = v;
                                      _previewed = false;
                                    }),
                                  ),
                                ),
                                SizedBox(
                                  width: 180,
                                  child: TextField(
                                    cursorHeight: 16,
                                    controller: _fillAllCtrl,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    decoration: _decoration(
                                      'Same qty in all',
                                      hint: 'e.g. 12',
                                    ),
                                    onSubmitted: (_) => _fillAll(),
                                  ),
                                ),
                                FilledButton.tonal(
                                  onPressed: _fillAll,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(72, 46),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text('Fill'),
                                ),
                                TextButton(
                                  onPressed: _clearQty,
                                  child: const Text('Clear'),
                                ),
                              ],
                            ),
                            if (_sizesError != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _sizesError!,
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            if (gridSizes.isEmpty)
                              Text(
                                'No sizes in this group',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade500,
                                ),
                              )
                            else
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: gridSizes
                                    .map(
                                      (s) => _SizeQtyCell(
                                        label: s.label,
                                        controller: _qtyCtrl(s.id),
                                        onChanged: () => setState(() {
                                          _previewed = false;
                                          _sizesError = null;
                                        }),
                                      ),
                                    )
                                    .toList(),
                              ),
                          ],
                        ),
                      ),
                      if (_previewed && _previewRows.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _SectionCard(
                          key: _previewKey,
                          step: 3,
                          title: 'Preview',
                          hint:
                              '${_previewRows.length} entries will be created',
                          child: _PreviewTable(rows: _previewRows),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$filledSizes sizes · $totalPairs pairs',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : AppIcon(
                            _previewed
                                ? AppIcons.saveOutlined
                                : AppIcons.visibilityOutlined,
                            size: 18,
                            color: theme.colorScheme.onPrimary,
                          ),
                    label: Text(
                      _previewed
                          ? 'Save ${_previewRows.length} Entries'
                          : 'Preview',
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _saving || isLoading
                        ? null
                        : (_previewed ? _save : _generatePreview),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Size grid cell: size label on top, qty box below ──────────────────────

class _SizeQtyCell extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;

  const _SizeQtyCell({
    required this.label,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    // Kuch likha hai (0 bhi) to highlight — khali size skip hota hai.
    final filled = int.tryParse(controller.text.trim()) != null;
    return Container(
      width: 72,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: filled ? primary : Colors.grey.shade300,
          width: filled ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: filled ? primary : Colors.grey.shade100,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(9),
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: filled ? Colors.white : Colors.black87,
              ),
            ),
          ),
          TextField(
            cursorHeight: 16,
            controller: controller,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            decoration: const InputDecoration(
              hintText: '–',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 10),
            ),
            onChanged: (_) => onChanged(),
          ),
        ],
      ),
    );
  }
}

// ── Helper widgets ────────────────────────────────────────────────────────

class _DialogHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onClose;

  const _DialogHeader({
    required this.title,
    required this.subtitle,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: AppIcon(AppIcons.addBoxOutlined, color: primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: primary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            icon: const AppIcon(
              AppIcons.close,
              size: 20,
              color: Color(0xFF6B7280),
            ),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// White rounded card that groups one numbered step of the form.
class _SectionCard extends StatelessWidget {
  final int step;
  final String title;
  final String? hint;
  final Widget child;

  const _SectionCard({
    super.key,
    required this.step,
    required this.title,
    this.hint,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 11,
                backgroundColor: theme.colorScheme.primary,
                child: Text(
                  '$step',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  hint ?? '',
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

// ── Preview table ─────────────────────────────────────────────────────────

class _StockRow {
  final String barcode;
  final StockLookupItem product;
  final StockLookupItem size;
  final StockLookupItem color;
  final StockLookupItem category;
  final StockLookupItem type;
  final StockLookupItem brand;
  final StockLookupItem? company;
  final int quantity;
  final double discount;

  const _StockRow({
    required this.barcode,
    required this.product,
    required this.size,
    required this.color,
    required this.category,
    required this.type,
    required this.brand,
    this.company,
    required this.quantity,
    this.discount = 0,
  });
}

class _PreviewTable extends StatelessWidget {
  final List<_StockRow> rows;
  const _PreviewTable({required this.rows});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Container(
              color: primary,
              child: Row(
                children: [
                  _hcell('Barcode', flex: 3),
                  _hcell('Size'),
                  _hcell('Color'),
                  _hcell('Category'),
                  _hcell('Type'),
                  _hcell('Qty', flex: 1),
                  _hcell('Disc.', flex: 1),
                ],
              ),
            ),
            ...rows.take(10).toList().asMap().entries.map((e) {
              final row = e.value;
              final even = e.key.isEven;
              return Container(
                color: even ? Colors.grey.shade50 : Colors.white,
                child: Row(
                  children: [
                    _dcell(
                      row.barcode,
                      flex: 3,
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        letterSpacing: 0.5,
                      ),
                    ),
                    _dcell(row.size.label),
                    _dcell(row.color.label),
                    _dcell(row.category.label),
                    _dcell(row.type.label),
                    _dcell('${row.quantity}', flex: 1),
                    _dcell('${row.discount.toStringAsFixed(0)}%', flex: 1),
                  ],
                ),
              );
            }),
            if (rows.length > 10)
              Container(
                width: double.infinity,
                color: Colors.grey.shade50,
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 12,
                ),
                child: Text(
                  '+ ${rows.length - 10} more entries...',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _hcell(String text, {int flex = 2}) => Expanded(
    flex: flex,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );

  Widget _dcell(String text, {int flex = 2, TextStyle? style}) => Expanded(
    flex: flex,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      child: Text(
        text,
        style: style ?? const TextStyle(fontSize: 12, color: Colors.black87),
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}
