import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/pagination/pagination.dart';
import 'package:safishoe_app/features/superadmin/head_office_stock/data/barcode_printer_service.dart';
import '../../data/model/stock_inventory_model.dart';
import '../providers/stock_inventory_provider.dart';
import '../widgets/add_stock_inventory_dialog.dart';
import '../../../report/presentation/widgets/report_summary_card.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/widget/stock_level_filter.dart';
import 'package:safishoe_app/core/widget/stock_size_variants.dart';
import 'package:safishoe_app/core/widget/b1g1_stock_badge.dart';
import 'package:safishoe_app/core/widget/stock_filter_dropdown.dart';
import 'package:safishoe_app/core/service/print/stock_report_printer.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/core/widget/app_dropdown.dart';
import 'package:safishoe_app/features/catalog/stock_lookup/stock_lookup_provider.dart';

/// Superadmin stock view — head office ka stock (`stock_inventory` table).
/// Warehouse se koi taalluq nahi. Add / Edit / Delete + barcode print/copy.
class HeadOfficeStockScreen extends ConsumerStatefulWidget {
  const HeadOfficeStockScreen({super.key});

  @override
  ConsumerState<HeadOfficeStockScreen> createState() =>
      _HeadOfficeStockScreenState();
}

class _HeadOfficeStockScreenState extends ConsumerState<HeadOfficeStockScreen> {
  final _searchCtrl = TextEditingController();
  bool _printing = false;

  /// Article whose sizes are open in the right-side slider (null = closed).
  StockInventoryModel? _selected;

  static String _key(StockInventoryModel s) =>
      '${s.productId}|${s.colorId}|${s.brandId}|${s.categoryId}|${s.typeId}';

  static String _subtitle(StockInventoryModel s) => [
    s.colorName,
    s.brandName,
    s.categoryName,
    s.typeName,
  ].whereType<String>().where((e) => e.isNotEmpty).join(' · ');

  StockSizesBody<StockInventoryModel> _sizesBody(
    StockInventoryModel s,
    Object? refreshToken,
  ) => StockSizesBody<StockInventoryModel>(
    key: ValueKey(_key(s)),
    loader: () => ref.read(stockInventoryRepositoryProvider).fetchVariants(s),
    refreshToken: refreshToken,
    sizeOf: (i) => i.sizeName ?? '—',
    barcodeOf: (i) => i.barcode,
    qtyOf: (i) => i.quantity,
    salePriceOf: (i) => i.salePrice,
    purchasePriceOf: (i) => i.purchasePrice,
    discountOf: (i) => i.discount,
    actionsOf: (i) => _RowActions(stock: i),
    badgeOf: (i) => B1g1StockBadge(
      variants: [
        (
          productId: i.productId,
          sizeId: i.sizeId,
          colorId: i.colorId,
          brandId: i.brandId,
          categoryId: i.categoryId,
          typeId: i.typeId,
        ),
      ],
    ),
  );

  void _open(StockInventoryModel s, bool isMobile, Object? refreshToken) {
    if (isMobile) {
      showStockSizesSheet<StockInventoryModel>(
        context,
        title: s.productName ?? '—',
        subtitle: _subtitle(s),
        body: _sizesBody(s, refreshToken),
      );
    } else {
      setState(() => _selected = s);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _print(StockFilterOptions options) async {
    final state = ref.read(headOfficeStockProvider);
    String? name(List<StockFilterOption> l, String key) {
      final id = state.filters[key];
      for (final o in l) {
        if (o.id == id) return o.label;
      }
      return null;
    }

    final labels = <String>[
      if (name(options.categories, 'category_id') case final v?) 'Category: $v',
      if (name(options.types, 'type_id') case final v?) 'Type: $v',
      if (state.filters['stock_level'] == 'low') 'Low Stock',
      if (state.filters['stock_level'] == 'out') 'Out of Stock',
      if (state.search.isNotEmpty) 'Search: ${state.search}',
    ];
    setState(() => _printing = true);
    try {
      final rows = await ref
          .read(stockInventoryRepositoryProvider)
          .fetchAllStock(search: state.search, filters: state.filters);
      await StockReportPrinter.print(
        title: 'Stock Inventory',
        rows: [
          for (final r in rows)
            StockReportRow(
              barcode: r.barcode,
              article: r.productName,
              brand: r.brandName,
              size: r.sizeName,
              color: r.colorName,
              category: r.categoryName,
              type: r.typeName,
              quantity: r.quantity,
              salePrice: r.salePrice,
            ),
        ],
        filterLabels: labels,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e, prefix: 'Print failed: '))),
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _openAddStock() async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AddStockInventoryDialog(),
    );
    ref.read(headOfficeStockProvider.notifier).refresh();
    ref.invalidate(headOfficeStockStatsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(headOfficeStockProvider);
    final notifier = ref.read(headOfficeStockProvider.notifier);
    final stats = ref.watch(headOfficeStockStatsProvider);
    final isMobile = MediaQuery.of(context).size.width < 768;
    final options =
        ref.watch(stockFilterOptionsProvider).asData?.value ??
        const StockFilterOptions();
    const filterKeys = ['category_id', 'type_id', 'stock_level'];
    final hasFilters =
        filterKeys.any((k) => state.filters[k] != null) ||
        state.search.isNotEmpty;

    final top = <Widget>[
      Padding(
        padding: EdgeInsets.fromLTRB(
          isMobile ? 16 : 24,
          isMobile ? 16 : 28,
          isMobile ? 16 : 24,
          isMobile ? 12 : 20,
        ),
        child: Row(
          children: [
            const Text(
              'Stock Inventory',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            IconButton(
              onPressed: () {
                notifier.refresh();
                ref.invalidate(headOfficeStockStatsProvider);
              },
              icon: const AppIcon(AppIcons.refresh, size: 18),
              tooltip: 'Refresh',
              color: AppColors.lightPrimary,
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _openAddStock,
              icon: const AppIcon(AppIcons.add, size: 18, color: Colors.white),
              label: const Text('Add Stock'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.lightPrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: _StatsCards(
          stats: stats.value ?? const HeadOfficeStockStats(),
          isMobile: isMobile,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              // Chhota rakha taake Print button Type ke sath usi line mein aaye.
              width: isMobile ? double.infinity : 250,
              child: TextField(
                cursorHeight: 16,
                controller: _searchCtrl,
                onChanged: notifier.setSearch,
                decoration: InputDecoration(
                  hintText: 'Search by barcode, article, brand...',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF8A8FA3),
                  ),
                  prefixIcon: const TextFieldIcon(
                    AppIcons.search,
                    size: 24,
                    color: Color(0xFF8A8FA3),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFE7E9F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFE7E9F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      color: AppColors.lightPrimary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            StockLevelFilter(
              level: state.filters['stock_level'] as String?,
              lowCount: stats.value?.lowCount ?? 0,
              outCount: stats.value?.outCount ?? 0,
              onChanged: (v) => notifier.setFilters({'stock_level': v}),
            ),
            StockFilterDropdown(
              label: 'Category',
              options: options.categories,
              value: state.filters['category_id'] as String?,
              onChanged: (v) => notifier.setFilters({'category_id': v}),
            ),
            StockFilterDropdown(
              label: 'Type',
              options: options.types,
              value: state.filters['type_id'] as String?,
              onChanged: (v) => notifier.setFilters({'type_id': v}),
            ),
            OutlinedButton.icon(
              onPressed: _printing ? null : () => _print(options),
              icon: _printing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const AppIcon(
                      AppIcons.printOutlined,
                      size: 18,
                      color: AppColors.lightPrimary,
                    ),
              label: const Text('Print'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.lightPrimary,
                side: const BorderSide(color: Color(0xFFE7E9F0)),
                backgroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            if (hasFilters)
              OutlinedButton.icon(
                onPressed: () {
                  _searchCtrl.clear();
                  notifier.setSearch('');
                  notifier.setFilters({
                    'category_id': null,
                    'type_id': null,
                    'stock_level': null,
                  });
                },
                icon: const AppIcon(
                  AppIcons.clear,
                  size: 18,
                  color: Colors.red,
                ),
                label: const Text('Clear'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade600,
                  side: BorderSide(color: Colors.red.shade200),
                  backgroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      // Phone: header, cards, filters and rows scroll together so the rows
      // are not squeezed out by the fixed top section.
      body: isMobile
          ? _MobileBody(
              top: top,
              state: state,
              notifier: notifier,
              onOpen: (s) => _open(s, true, state.rows),
            )
          : Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...top,
                    Expanded(
                      child: _DesktopTable(
                        state: state,
                        notifier: notifier,
                        onOpen: (s) => _open(s, false, state.rows),
                      ),
                    ),
                  ],
                ),
                if (_selected != null)
                  StockSizesOverlay<StockInventoryModel>(
                    title: _selected!.productName ?? '—',
                    subtitle: _subtitle(_selected!),
                    onClose: () => setState(() => _selected = null),
                    body: _sizesBody(_selected!, state.rows),
                  ),
              ],
            ),
    );
  }
}

// ── Summary cards ────────────────────────────────────────────────────────

/// Total Articles / Total Stock / Total Purchase Price / Total Sale Price —
/// desktop par ek hi row mein, mobile par 2 per row.
class _StatsCards extends StatelessWidget {
  final HeadOfficeStockStats stats;
  final bool isMobile;
  const _StatsCards({required this.stats, required this.isMobile});

  @override
  Widget build(BuildContext context) {
    final cards = [
      ReportSummaryCard(
        label: 'Total Articles',
        value: groupThousands(stats.totalSkus),
        icon: AppIcons.categoryOutlined,
        color: const Color(0xFF6C4DE0),
      ),
      ReportSummaryCard(
        label: 'Total Stock',
        value: '${groupThousands(stats.totalQty)} pairs',
        icon: AppIcons.warehouseOutlined,
        color: AppColors.lightPrimary,
      ),
      ReportSummaryCard(
        label: 'Total Purchase Price',
        value: 'Rs. ${groupThousands(stats.totalPurchaseValue.round())}',
        icon: AppIcons.shoppingCartCheckoutOutlined,
        color: const Color(0xFFE08A00),
      ),
      ReportSummaryCard(
        label: 'Total Sale Price',
        value: 'Rs. ${groupThousands(stats.totalValue.round())}',
        icon: AppIcons.pointOfSaleOutlined,
        color: const Color(0xFF22A06B),
      ),
    ];
    if (isMobile) {
      return LayoutBuilder(
        builder: (context, c) {
          const gap = 12.0;
          final w = (c.maxWidth - gap) / 2;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final card in cards) SizedBox(width: w, child: card),
            ],
          );
        },
      );
    }
    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 14),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }
}

// ── Shared actions ───────────────────────────────────────────────────────

Future<void> _refresh(WidgetRef ref) async {
  await ref.read(headOfficeStockProvider.notifier).refresh();
  ref.invalidate(headOfficeStockStatsProvider);
}

void _copyBarcode(BuildContext context, String barcode) {
  Clipboard.setData(ClipboardData(text: barcode));
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('Barcode copied: $barcode'),
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
}

void _confirmDelete(
  BuildContext context,
  WidgetRef ref,
  StockInventoryModel s,
) {
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Delete Stock Entry'),
      content: Text('Delete barcode "${s.barcode}"?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () async {
            Navigator.pop(context);
            final err = await ref
                .read(headOfficeStockActionsProvider)
                .deleteStock(s.id);
            await _refresh(ref);
            if (err != null && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(friendlyError(err, prefix: 'Error: '))),
              );
            }
          },
          child: const Text('Delete'),
        ),
      ],
    ),
  );
}

void _showEditDialog(
  BuildContext context,
  WidgetRef ref,
  StockInventoryModel s,
) {
  final qtyCtrl = TextEditingController(text: s.quantity.toString());
  final discountCtrl = TextEditingController(
    text: s.discount.toStringAsFixed(0),
  );
  final formKey = GlobalKey<FormState>();
  bool saving = false;
  String sizeId = s.sizeId;
  String colorId = s.colorId;
  String brandId = s.brandId;
  String categoryId = s.categoryId;
  String typeId = s.typeId;
  String? companyId = s.companyId;
  String? attrError;

  StockLookupItem? pick(List<StockLookupItem> l, String? id) {
    for (final i in l) {
      if (i.id == id) return i;
    }
    return null;
  }

  showDialog(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (dialogCtx, setDialogState) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Edit Stock',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        content: SizedBox(
          width: 440,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.productName ?? s.barcode,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Consumer(
                    builder: (_, cref, __) {
                      final sizes =
                          cref.watch(stockSizesProvider).value ??
                          const <StockLookupItem>[];
                      final colors =
                          cref.watch(stockColorsProvider).value ??
                          const <StockLookupItem>[];
                      final brands =
                          cref.watch(stockBrandsProvider).value ??
                          const <StockLookupItem>[];
                      final cats =
                          cref.watch(stockCategoriesProvider).value ??
                          const <StockLookupItem>[];
                      final types =
                          cref.watch(stockTypesProvider).value ??
                          const <StockLookupItem>[];
                      final comps =
                          cref.watch(stockCompaniesProvider).value ??
                          const <StockLookupItem>[];
                      Widget dd(
                        String label,
                        List<StockLookupItem> items,
                        String? cur,
                        void Function(StockLookupItem?) on,
                      ) {
                        return AppSearchDropdown<StockLookupItem>(
                          label: label,
                          items: items,
                          selectedItem: pick(items, cur),
                          itemLabel: (i) => i.label,
                          onChanged: (v) => setDialogState(() {
                            attrError = null;
                            on(v);
                          }),
                        );
                      }

                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: dd(
                                  'Color',
                                  colors,
                                  colorId,
                                  (v) => colorId = v?.id ?? colorId,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: dd(
                                  'Size',
                                  sizes,
                                  sizeId,
                                  (v) => sizeId = v?.id ?? sizeId,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: dd(
                                  'Brand',
                                  brands,
                                  brandId,
                                  (v) => brandId = v?.id ?? brandId,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: dd(
                                  'Category',
                                  cats,
                                  categoryId,
                                  (v) => categoryId = v?.id ?? categoryId,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: dd(
                                  'Type',
                                  types,
                                  typeId,
                                  (v) => typeId = v?.id ?? typeId,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: dd(
                                  'Company',
                                  comps,
                                  companyId,
                                  (v) => companyId = v?.id,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Changes apply to this article everywhere: branch stock, assigned stock, returns, purchase and sale records.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey,
                            ),
                          ),
                          if (attrError != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              attrError!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.red,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                        ],
                      );
                    },
                  ),
                  TextFormField(
                    cursorHeight: 16,
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Quantity *',
                      prefixIcon: const TextFieldIcon(
                        AppIcons.numbersOutlined,
                        size: 24,
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 0) return 'Enter a valid quantity';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    cursorHeight: 16,
                    controller: discountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Discount %',
                      prefixIcon: const TextFieldIcon(
                        AppIcons.percentOutlined,
                        size: 24,
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').trim());
                      if (n == null || n < 0) return 'Enter a valid discount';
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.lightPrimary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: saving
                ? null
                : () async {
                    if (!formKey.currentState!.validate()) return;
                    setDialogState(() => saving = true);
                    final actions = ref.read(headOfficeStockActionsProvider);
                    final changed =
                        sizeId != s.sizeId ||
                        colorId != s.colorId ||
                        brandId != s.brandId ||
                        categoryId != s.categoryId ||
                        typeId != s.typeId ||
                        companyId != s.companyId;
                    if (changed) {
                      final aErr = await actions.updateAttributes(
                        stockId: s.id,
                        sizeId: sizeId,
                        colorId: colorId,
                        brandId: brandId,
                        categoryId: categoryId,
                        typeId: typeId,
                        companyId: companyId,
                      );
                      if (aErr != null) {
                        setDialogState(() {
                          saving = false;
                          attrError = aErr;
                        });
                        return;
                      }
                    }
                    final qtyErr = await actions.updateQuantity(
                      s.id,
                      int.parse(qtyCtrl.text.trim()),
                    );
                    final discErr = await actions.updateDiscount(
                      s.id,
                      double.parse(discountCtrl.text.trim()),
                    );
                    final err = qtyErr ?? discErr;
                    await _refresh(ref);
                    if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            err == null
                                ? 'Stock updated successfully!'
                                : friendlyError(err, prefix: 'Error: '),
                          ),
                        ),
                      );
                    }
                  },
            child: saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

void _showPrintDialog(BuildContext context, StockInventoryModel s) {
  showDialog(
    context: context,
    builder: (_) => _BarcodeLabel(stock: s),
  );
}

class _RowActions extends ConsumerWidget {
  final StockInventoryModel stock;
  const _RowActions({required this.stock});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _actionBtn(
          icon: AppIcons.editOutlined,
          color: AppColors.lightPrimary,
          tooltip: 'Edit',
          onPressed: () => _showEditDialog(context, ref, stock),
        ),
        _actionBtn(
          icon: AppIcons.copyOutlined,
          color: Colors.blueGrey,
          tooltip: 'Copy barcode',
          onPressed: () => _copyBarcode(context, stock.barcode),
        ),
        _actionBtn(
          icon: AppIcons.printOutlined,
          color: AppColors.lightPrimary,
          tooltip: 'Print label',
          onPressed: () => _showPrintDialog(context, stock),
        ),
        _actionBtn(
          icon: AppIcons.deleteOutline,
          color: Colors.red,
          tooltip: 'Delete',
          onPressed: () => _confirmDelete(context, ref, stock),
        ),
      ],
    );
  }

  Widget _actionBtn({
    required String icon,
    required Color color,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      icon: AppIcon(icon, size: 18, color: color),
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      splashRadius: 18,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
    );
  }
}

// ── Desktop table ────────────────────────────────────────────────────────

/// Column flex weights — columns available width mein phail/sikud jate hain,
/// is liye table window mein fit hoti hai. Sirf bohut choti window par
/// (_kTableMinWidth se kam) horizontal scroll aata hai.
const _kColFlex = <int>[
  6, // #
  20, // Barcode
  32, // Article (neeche color / size / brand / category / type)
  15, // Purchase Price
  15, // Sale Price
  7, // Qty
  8, // Discount
  17, // Actions
];
const _kTableMinWidth = 760;

class _DesktopTable extends StatefulWidget {
  final PaginatedListState<StockInventoryModel> state;
  final HeadOfficeStockNotifier notifier;
  final void Function(StockInventoryModel) onOpen;
  const _DesktopTable({
    required this.state,
    required this.notifier,
    required this.onOpen,
  });

  @override
  State<_DesktopTable> createState() => _DesktopTableState();
}

class _DesktopTableState extends State<_DesktopTable> {
  PaginatedListState<_Grp> _groupedState(
    PaginatedListState<StockInventoryModel> st,
  ) => _groupState(st);

  final _hScroll = ScrollController();

  @override
  void dispose() {
    _hScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const headerStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: Colors.white,
      letterSpacing: 0.3,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E9F0)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tableWidth = constraints.maxWidth > _kTableMinWidth
                  ? constraints.maxWidth
                  : _kTableMinWidth.toDouble();
              return Scrollbar(
                controller: _hScroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _hScroll,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableWidth,
                    child: Column(
                      children: [
                        Container(
                          decoration: const BoxDecoration(
                            color: AppColors.lightPrimary,
                            border: Border(
                              bottom: BorderSide(color: Color(0xFFE7E9F0)),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: const Row(
                            children: [
                              _TH('#', w: 0, style: headerStyle),
                              _TH('Barcode', w: 1, style: headerStyle),
                              _TH('Article', w: 2, style: headerStyle),
                              _TH('Purchase Price', w: 3, style: headerStyle),
                              _TH('Sale Price', w: 4, style: headerStyle),
                              _TH('Qty', w: 5, style: headerStyle),
                              _TH('Discount', w: 6, style: headerStyle),
                              _TH('Actions', w: 7, style: headerStyle),
                            ],
                          ),
                        ),
                        Expanded(
                          child: PaginatedListView<_Grp>(
                            state: _groupedState(widget.state),
                            padding: EdgeInsets.zero,
                            onLoadMore: widget.notifier.loadMore,
                            onRefresh: widget.notifier.refresh,
                            emptyText: 'No stock entries found',
                            separatorBuilder: (_, __) => const Divider(
                              height: 1,
                              color: Color(0xFFE7E9F0),
                            ),
                            itemBuilder: (_, g, index) {
                              final serial = index + 1;
                              return InkWell(
                                onTap: () => widget.onOpen(g.first),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      _cell('$serial', i: 0),
                                      _cell(g.barcodeLabel, i: 1, mono: true),
                                      _articleCell(g, i: 2),
                                      _cell('Rs ${g.purchaseText}', i: 3),
                                      _cell(
                                        'Rs ${g.saleText}',
                                        i: 4,
                                        bold: true,
                                      ),
                                      _cell('${g.qty}', i: 5),
                                      _cell(g.discountText, i: 6),
                                      Expanded(
                                        flex: _kColFlex[7],
                                        child: TextButton.icon(
                                          onPressed: () =>
                                              widget.onOpen(g.first),
                                          icon: const AppIcon(
                                            AppIcons.visibilityOutlined,
                                            size: 16,
                                          ),
                                          label: Text(g.sizesLabel),
                                        ),
                                      ),
                                    ],
                                  ),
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
            },
          ),
        ),
      ),
    );
  }

  /// Sale Invoice ke Article dropdown jaisa — naam, neeche variant ki detail.
  Widget _articleCell(_Grp g, {required int i}) => Expanded(
    flex: _kColFlex[i],
    child: Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  g.first.productName ?? '—',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF1A1D2E),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              B1g1StockBadge(variants: g.variants),
            ],
          ),
          if (g.articleLine.isNotEmpty)
            Text(
              g.articleLine,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3)),
            ),
        ],
      ),
    ),
  );

  Widget _cell(
    String text, {
    required int i,
    bool bold = false,
    bool mono = false,
  }) => Expanded(
    flex: _kColFlex[i],
    child: Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          color: const Color(0xFF1A1D2E),
          fontFamily: mono ? 'monospace' : null,
          fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
    ),
  );
}

class _TH extends StatelessWidget {
  final String text;
  final int w;
  final TextStyle style;
  const _TH(this.text, {required this.w, required this.style});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: _kColFlex[w],
      child: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Text(text, style: style, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

class _MobileBody extends StatelessWidget {
  final List<Widget> top;
  final PaginatedListState<StockInventoryModel> state;
  final HeadOfficeStockNotifier notifier;
  final void Function(StockInventoryModel) onOpen;
  const _MobileBody({
    required this.top,
    required this.state,
    required this.notifier,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    Widget? status;
    if (state.showInitialLoader) {
      status = const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (state.showFirstError) {
      status = Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: ErrorView(error: state.error, onRetry: notifier.refresh),
        ),
      );
    } else if (state.showEmpty) {
      status = const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text('No stock entries found')),
      );
    }
    final rows = _groupState(state).rows;
    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels >= n.metrics.maxScrollExtent - 400) {
            notifier.loadMore();
          }
          return false;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            ...top,
            if (status != null)
              status
            else
              for (var index = 0; index < rows.length; index++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _MobileCard(
                    g: rows[index],
                    serial: index + 1,
                    onTap: () => onOpen(rows[index].first),
                  ),
                ),
            if (state.isLoadingMore)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MobileCard extends StatelessWidget {
  final _Grp g;
  final int serial;
  final VoidCallback onTap;
  const _MobileCard({
    required this.g,
    required this.serial,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E9F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$serial. ${g.first.productName ?? g.first.barcode}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                B1g1StockBadge(variants: g.variants),
                const SizedBox(width: 8),
                Text(
                  g.sizesLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightPrimary,
                  ),
                ),
                const AppIcon(
                  AppIcons.chevronRight,
                  size: 18,
                  color: Color(0xFF8A8FA3),
                ),
              ],
            ),
            if (g.articleLine.isNotEmpty)
              Text(
                g.articleLine,
                style: const TextStyle(fontSize: 12, color: Color(0xFF5A5F73)),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _chip('Purchase', 'Rs ${g.purchaseText}'),
                _chip(
                  'Sale',
                  'Rs ${g.saleText}',
                  color: AppColors.lightPrimary,
                ),
                _chip('Qty', '${g.qty}', color: const Color(0xFF2E7D32)),
                _chip(
                  'Discount',
                  g.discountText,
                  color: Colors.orange.shade800,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, String value, {Color? color}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xFFF7F8FC),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE7E9F0)),
    ),
    child: RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 11),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(color: Color(0xFF8A8FA3)),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: color ?? const Color(0xFF1A1D2E),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );
}

// ── Barcode label dialog ─────────────────────────────────────────────────

class _BarcodeLabel extends StatelessWidget {
  final StockInventoryModel stock;
  const _BarcodeLabel({required this.stock});

  @override
  Widget build(BuildContext context) {
    const primary = AppColors.lightPrimary;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const AppIcon(AppIcons.printOutlined, color: primary),
                  const SizedBox(width: 8),
                  const Text(
                    'Barcode Label',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const AppIcon(AppIcons.close),
                    onPressed: () => Navigator.pop(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.grey.shade300, width: 1.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    const Text(
                      'Safi Shoe',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: primary,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _BarcodeBars(barcode: stock.barcode),
                    const SizedBox(height: 6),
                    Text(
                      stock.barcode,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Divider(color: Colors.grey.shade200, height: 1),
                    const SizedBox(height: 12),
                    _LabelDetail(
                      icon: AppIcons.formatSizeOutlined,
                      label: 'Size',
                      value: stock.sizeName ?? '—',
                    ),
                    const SizedBox(height: 6),
                    _LabelDetail(
                      icon: AppIcons.colorLensOutlined,
                      label: 'Color',
                      value: stock.colorName ?? '—',
                    ),
                    const SizedBox(height: 6),
                    _LabelDetail(
                      icon: AppIcons.categoryOutlined,
                      label: 'Category',
                      value: stock.categoryName ?? '—',
                    ),
                    const SizedBox(height: 6),
                    _LabelDetail(
                      icon: AppIcons.styleOutlined,
                      label: 'Type',
                      value: stock.typeName ?? '—',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const AppIcon(AppIcons.copyOutlined, size: 16),
                      label: const Text('Copy'),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: stock.barcode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Barcode copied!'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      icon: const AppIcon(AppIcons.printOutlined, size: 16),
                      label: const Text('Print'),
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () async {
                        Navigator.pop(context);
                        await BarcodePrintService.printLabelFields(
                          barcode: stock.barcode,
                          sizeName: stock.sizeName,
                          colorName: stock.colorName,
                          categoryName: stock.categoryName,
                          typeName: stock.typeName,
                          productName: stock.productName,
                          salePrice: stock.salePrice,
                          discount: stock.discount,
                        );
                      },
                    ),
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

class _BarcodeBars extends StatelessWidget {
  final String barcode;
  const _BarcodeBars({required this.barcode});

  @override
  Widget build(BuildContext context) {
    final digits = barcode.split('').map((c) => int.tryParse(c) ?? 1).toList();
    return SizedBox(
      height: 48,
      width: double.infinity,
      child: CustomPaint(painter: _BarcodePainter(digits: digits)),
    );
  }
}

class _BarcodePainter extends CustomPainter {
  final List<int> digits;
  const _BarcodePainter({required this.digits});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black;

    // Pehle har bar / gap ki relative chaurai (unit mein) nikalo, phir poore
    // pattern ko available width mein scale karo — bars kabhi card se bahar nahi.
    final bars = <(double, bool)>[]; // (width, isBlack)
    for (final d in digits) {
      for (int j = 0; j < 4; j++) {
        bars.add((1 + ((d + j) % 3) * 0.5, j.isEven));
        bars.add((0.4, false)); // gap
      }
    }
    final totalUnits = bars.fold<double>(0, (sum, b) => sum + b.$1);
    if (totalUnits <= 0) return;
    final unit = size.width / totalUnits;

    double x = 0;
    for (final (w, black) in bars) {
      if (black) {
        canvas.drawRect(Rect.fromLTWH(x, 0, w * unit, size.height), paint);
      }
      x += w * unit;
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter old) => old.digits != digits;
}

class _LabelDetail extends StatelessWidget {
  final String icon;
  final String label;
  final String value;

  const _LabelDetail({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AppIcon(icon, size: 14, color: Colors.grey.shade500),
        const SizedBox(width: 6),
        Text(
          '$label:',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// One list row = every size of an article (same product, color, brand,
/// category and type) rolled together.
class _Grp {
  final StockGroup<StockInventoryModel> group;
  const _Grp(this.group);

  List<StockInventoryModel> get _items => group.items;
  StockInventoryModel get first => group.first;
  Iterable<StockVariantIds> get variants => _items.map(
    (i) => (
      productId: i.productId,
      sizeId: i.sizeId,
      colorId: i.colorId,
      brandId: i.brandId,
      categoryId: i.categoryId,
      typeId: i.typeId,
    ),
  );

  int get qty => _items.fold(0, (s, i) => s + i.quantity);
  String get sizesLabel => _items.length == 1
      ? 'Size ${first.sizeName ?? '—'}'
      : '${_items.length} sizes';
  String get barcodeLabel =>
      _items.length == 1 ? first.barcode : '${_items.length} barcodes';
  String get articleLine => [
    first.colorName,
    first.brandName,
    first.categoryName,
    first.typeName,
  ].whereType<String>().where((e) => e.isNotEmpty).join(' • ');
  String get purchaseText => sameOrRange(
    _items.map((i) => i.purchasePrice),
    (v) => v.toStringAsFixed(0),
  );
  String get saleText =>
      sameOrRange(_items.map((i) => i.salePrice), (v) => v.toStringAsFixed(0));
  String get discountText => sameOrRange(
    _items.map((i) => i.discount),
    (v) => '${v.toStringAsFixed(0)}%',
  );
}

String _groupKey(StockInventoryModel s) =>
    '${s.productId}|${s.colorId}|${s.brandId}|${s.categoryId}|${s.typeId}';

/// Same state with the loaded rows rolled up into one entry per article.
PaginatedListState<_Grp> _groupState(
  PaginatedListState<StockInventoryModel> st,
) => PaginatedListState<_Grp>(
  rows: groupStock<StockInventoryModel>(
    st.rows,
    _groupKey,
  ).map(_Grp.new).toList(),
  totalCount: st.totalCount,
  page: st.page,
  pageSize: st.pageSize,
  isFirstLoad: st.isFirstLoad,
  isLoadingMore: st.isLoadingMore,
  isRefreshing: st.isRefreshing,
  error: st.error,
  loadMoreError: st.loadMoreError,
  search: st.search,
  filters: st.filters,
);
