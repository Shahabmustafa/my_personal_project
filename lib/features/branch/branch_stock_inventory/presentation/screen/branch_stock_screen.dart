import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/pagination/pagination.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import '../../data/datasource/branch_stock_datasource.dart'
    show BranchStockDatasource, BranchStockView;
import '../../data/model/branch_stock_model.dart';
import '../povider/branch_stock_provider.dart';
import '../widgets/edit_branch_stock_dialog.dart';
import 'package:safishoe_app/core/service/print/stock_report_printer.dart';
import 'package:safishoe_app/core/widget/stock_filter_dropdown.dart';
import '../../../shared/current_branch_provider.dart';
import '../../../../superadmin/branch/data/model/branch_model.dart';
import '../../../../superadmin/branch/presentation/providers/branch_provider.dart';
import 'package:safishoe_app/core/widget/branch_filter_dropdown.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/widget/stock_level_filter.dart';
import 'package:safishoe_app/core/widget/stock_size_variants.dart';
import 'package:safishoe_app/core/widget/b1g1_stock_badge.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/error_view.dart';

class BranchStockScreen extends ConsumerStatefulWidget {
  /// Poora stock (default), sirf Buy 1 Get 1 stock, ya sirf discount stock.
  final BranchStockView view;

  /// Head office mode: saari branches ka stock, branch dropdown aur column ke
  /// saath. Sirf [BranchStockView.all] ke liye.
  final bool allBranches;
  const BranchStockScreen({
    super.key,
    this.view = BranchStockView.all,
    this.allBranches = false,
  });

  @override
  ConsumerState<BranchStockScreen> createState() => _BranchStockScreenState();
}

class _BranchStockScreenState extends ConsumerState<BranchStockScreen> {
  late final _provider = widget.allBranches
      ? allBranchStockProvider
      : branchStockProviderFor(widget.view);

  String get _title =>
      widget.allBranches ? 'All Branch Stock' : widget.view.title;

  /// Head office mode mein branch id → naam.
  Map<String, String> get _branchNames => {
    for (final b in ref.read(branchProvider).branches) b.id: b.branchName,
  };

  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  static const _primary = AppColors.lightPrimary;

  @override
  void initState() {
    super.initState();
    if (widget.allBranches) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(branchProvider).branches.isEmpty) {
          ref.read(branchProvider.notifier).loadAllBranches();
        }
      });
    }
    _scrollCtrl.addListener(() {
      if (!_scrollCtrl.hasClients) return;
      final pos = _scrollCtrl.position;
      if (pos.pixels >= pos.maxScrollExtent - 400) {
        ref.read(_provider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(branchStockStatsProvider);
    ref.invalidate(allBranchStockStatsProvider);
    ref.invalidate(branchViewStatsProvider);
    await ref.read(_provider.notifier).refresh();
  }

  bool _printing = false;

  /// Article whose sizes are open in the right-side slider (null = closed).
  BranchStockModel? _selected;

  static String _key(BranchStockModel s) =>
      '${s.branchId}|${s.productId}|${s.colorId}|${s.brandId}|${s.categoryId}|${s.typeId}';

  String _subtitle(BranchStockModel s) => [
    if (widget.allBranches) _branchNames[s.branchId],
    s.colorName,
    s.categoryName,
    s.typeName,
  ].whereType<String>().join(' · ');

  StockSizesBody<BranchStockModel> _sizesBody(
    BranchStockModel s,
    Object? refreshToken,
  ) => StockSizesBody<BranchStockModel>(
    key: ValueKey(_key(s)),
    loader: () => ref
        .read(branchStockRepositoryProvider)
        .fetchVariants(s, branchId: s.branchId),
    refreshToken: refreshToken,
    sizeOf: (i) => i.sizeName ?? '—',
    barcodeOf: (i) => i.barcode,
    qtyOf: (i) => i.quantity,
    salePriceOf: (i) => i.salePrice,
    purchasePriceOf: widget.allBranches ? (i) => i.purchasePrice : null,
    discountOf: (i) => i.discount,
    // Sirf head office edit kar sakta hai, branch ko sirf dekhna hai.
    actionsOf: widget.allBranches
        ? (i) => TextButton.icon(
            onPressed: () => _edit(i),
            icon: const AppIcon(
              AppIcons.editOutlined,
              size: 14,
              color: _primary,
            ),
            label: const Text('Edit'),
          )
        : null,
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

  Future<void> _edit(BranchStockModel item) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => EditBranchStockDialog(
        item: item,
        branchName: _branchNames[item.branchId] ?? '—',
      ),
    );
    if (saved != true || !mounted) return;
    // Phone par sizes sheet purana data dikhati rehti — band kar dein.
    if (Responsive(context).isMobile) Navigator.of(context).pop();
    _refresh();
    AppToast.success('Stock updated');
  }

  PaginatedListState<_Grp> _groupedState(
    PaginatedListState<BranchStockModel> st,
  ) => PaginatedListState<_Grp>(
    rows: groupStock<BranchStockModel>(st.rows, _key).map(_Grp.new).toList(),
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

  void _open(BranchStockModel s, bool isMobile, Object? refreshToken) {
    if (isMobile) {
      showStockSizesSheet<BranchStockModel>(
        context,
        title: s.productName ?? '—',
        subtitle: _subtitle(s),
        body: _sizesBody(s, refreshToken),
      );
    } else {
      setState(() => _selected = s);
    }
  }

  Future<void> _print(StockFilterOptions options) async {
    final state = ref.read(_provider);
    String? name(List<StockFilterOption> l, String key) {
      final id = state.filters[key];
      for (final o in l) {
        if (o.id == id) return o.label;
      }
      return null;
    }

    final branchNames = _branchNames;
    final labels = <String>[
      if (branchNames[state.filters['branch_id']] case final v?) 'Branch: $v',
      if (name(options.categories, 'category_id') case final v?) 'Category: $v',
      if (name(options.types, 'type_id') case final v?) 'Type: $v',
      if (name(options.sizes, 'size_id') case final v?) 'Size: $v',
      if (state.filters['stock_level'] == 'low') 'Low Stock',
      if (state.filters['stock_level'] == 'out') 'Out of Stock',
      if (state.search.isNotEmpty) 'Search: ${state.search}',
    ];
    setState(() => _printing = true);
    try {
      final rows = await ref
          .read(branchStockRepositoryProvider)
          .fetchAllStock(
            branchId: widget.allBranches
                ? BranchStockDatasource.allBranchesId
                : ref.read(currentBranchIdProvider),
            search: state.search,
            filters: state.filters,
            view: widget.view,
          );
      await StockReportPrinter.print(
        title: _title,
        rows: [
          for (final r in rows)
            StockReportRow(
              branch: widget.allBranches ? branchNames[r.branchId] : null,
              barcode: r.barcode,
              article: r.productName,
              size: r.sizeName,
              color: r.colorName,
              category: r.categoryName,
              type: r.typeName,
              quantity: r.quantity,
              salePrice: r.salePrice,
            ),
        ],
        filterLabels: labels,
        showBrand: false,
        showBranch: widget.allBranches,
      );
    } catch (e) {
      if (mounted) {
        AppToast.error(friendlyError(e, prefix: 'Print failed: '));
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  /// Phone layout: the whole page is one scrolling list (header, cards and
  /// filters first, then a card per stock row) so the rows always get room.
  Widget _buildMobileList(
    dynamic state,
    dynamic notifier,
    BranchStockStats stats,
    List<Widget> top,
  ) {
    final rows = groupStock<BranchStockModel>(
      state.rows as List<BranchStockModel>,
      _key,
    ).map(_Grp.new).toList();
    Widget? status;
    if (state.showInitialLoader) {
      status = const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: AppLoading(),
      );
    } else if (state.showFirstError) {
      status = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: ErrorView(error: state.error, onRetry: _refresh),
        ),
      );
    } else if (state.showEmpty) {
      status = SizedBox(
        height: 240,
        child: _EmptyView(isSearch: state.search.isNotEmpty),
      );
    }

    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: ListView.builder(
        controller: _scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        itemCount: 2 + (status == null ? rows.length : 0),
        itemBuilder: (context, i) {
          if (i == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [...top, const SizedBox(height: 4)],
            );
          }
          if (status != null) return status;
          if (i == rows.length + 1) {
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: state.isLoadingMore
                  ? const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : Center(
                      child: Text(
                        '${rows.length} articles · ${groupThousands(state.totalCount)} products · '
                        'Total: ${groupThousands(stats.totalQuantity)} pairs',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF8A8FA3),
                        ),
                      ),
                    ),
            );
          }
          final g = rows[i - 1];
          return _StockCard(
            item: g,
            branchName: widget.allBranches
                ? _branchNames[g.first.branchId] ?? '—'
                : null,
            onTap: () => _open(g.first, true, state.rows),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_provider);
    final notifier = ref.read(_provider.notifier);
    final branches = widget.allBranches
        ? ref.watch(branchProvider).branches
        : const <BranchModel>[];
    final branchNames = {for (final b in branches) b.id: b.branchName};
    final stats =
        (widget.allBranches
                ? ref.watch(allBranchStockStatsProvider)
                : widget.view == BranchStockView.all
                ? ref.watch(branchStockStatsProvider)
                : ref.watch(branchViewStatsProvider(widget.view)))
            .asData
            ?.value ??
        const BranchStockStats();

    final options =
        ref.watch(stockFilterOptionsProvider).asData?.value ??
        const StockFilterOptions();
    const filterKeys = [
      'branch_id',
      'category_id',
      'type_id',
      'brand_id',
      'size_id',
      'stock_level',
    ];
    final hasFilters =
        filterKeys.any((k) => state.filters[k] != null) ||
        state.search.isNotEmpty;

    final isMobile = Responsive(context).isMobile;

    final top = <Widget>[
      // ── Header ────────────────────────────────────────────────────
      Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const AppIcon(
              AppIcons.inventory2Outlined,
              color: _primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A1A2E),
                  ),
                ),
                TotalCountLabel(label: 'Products', count: state.totalCount),
              ],
            ),
          ),
          Tooltip(
            message: 'Refresh',
            child: InkWell(
              onTap: state.isRefreshing ? null : _refresh,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE7E9F0)),
                ),
                child: state.isRefreshing
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: Padding(
                          padding: EdgeInsets.all(3),
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                      )
                    : const AppIcon(
                        AppIcons.refresh,
                        color: _primary,
                        size: 20,
                      ),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),

      // ── Summary Cards ─────────────────────────────────────────────
      if (isMobile) ...[
        Row(
          children: [
            _SummaryCard(
              label: 'Total Pairs',
              value: groupThousands(stats.totalQuantity),
              icon: AppIcons.straightenOutlined,
              color: Colors.green.shade700,
            ),
          ],
        ),
        if (widget.allBranches) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              _SummaryCard(
                label: 'Total Purchase Price',
                value:
                    'Rs. ${groupThousands(stats.totalPurchasePrice.round())}',
                icon: AppIcons.sellOutlined,
                color: Colors.teal.shade700,
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            _SummaryCard(
              label: 'Total Sale Price',
              value: 'Rs. ${groupThousands(stats.totalSalePrice.round())}',
              icon: AppIcons.sellOutlined,
              color: const Color(0xFF6C4DE0),
            ),
          ],
        ),
      ] else
        Row(
          children: [
            _SummaryCard(
              label: 'Total Pairs',
              value: groupThousands(stats.totalQuantity),
              icon: AppIcons.straightenOutlined,
              color: Colors.green.shade700,
            ),
            const SizedBox(width: 12),
            if (widget.allBranches) ...[
              _SummaryCard(
                label: 'Total Purchase Price',
                value:
                    'Rs. ${groupThousands(stats.totalPurchasePrice.round())}',
                icon: AppIcons.sellOutlined,
                color: Colors.teal.shade700,
              ),
              const SizedBox(width: 12),
            ],
            _SummaryCard(
              label: 'Total Sale Price',
              value: 'Rs. ${groupThousands(stats.totalSalePrice.round())}',
              icon: AppIcons.sellOutlined,
              color: const Color(0xFF6C4DE0),
            ),
          ],
        ),
      const SizedBox(height: 16),

      // ── Filters ───────────────────────────────────────────────────
      ...[
        if (isMobile)
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isMobile ? double.infinity : 230,
                ),
                child: TextField(
                  cursorHeight: 16,
                  controller: _searchCtrl,
                  onChanged: notifier.setSearch,
                  decoration: InputDecoration(
                    hintText: 'Search by article, barcode, size, color...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF8A8FA3),
                    ),
                    prefixIcon: const TextFieldIcon(
                      AppIcons.search,
                      color: Color(0xFF8A8FA3),
                      size: 18,
                    ),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const AppIcon(
                              AppIcons.clear,
                              size: 18,
                              color: Color(0xFF8A8FA3),
                            ),
                            onPressed: () {
                              _searchCtrl.clear();
                              notifier.setSearch('');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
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
                      borderSide: const BorderSide(color: _primary, width: 1.5),
                    ),
                  ),
                ),
              ),
              if (widget.allBranches)
                BranchFilterDropdown(
                  label: 'Branch',
                  allLabel: 'All Branches',
                  options: branchNames,
                  value: state.filters['branch_id'] as String?,
                  onChanged: (v) {
                    setState(() => _selected = null);
                    notifier.setFilters({'branch_id': v});
                  },
                ),
              StockLevelFilter(
                level: state.filters['stock_level'] as String?,
                lowCount: stats.lowCount,
                outCount: stats.outCount,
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
                        color: _primary,
                      ),
                label: const Text('Print'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primary,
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
                      'branch_id': null,
                      'category_id': null,
                      'type_id': null,
                      'brand_id': null,
                      'size_id': null,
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
          )
        else ...[
          // Row 1: search + dropdown filters (ek line mein).
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: SizedBox(
                  child: TextField(
                    cursorHeight: 16,
                    controller: _searchCtrl,
                    onChanged: notifier.setSearch,
                    decoration: InputDecoration(
                      hintText: 'Search by article, barcode, size, color...',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF8A8FA3),
                      ),
                      prefixIcon: const TextFieldIcon(
                        AppIcons.search,
                        color: Color(0xFF8A8FA3),
                        size: 18,
                      ),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const AppIcon(
                                AppIcons.clear,
                                size: 18,
                                color: Color(0xFF8A8FA3),
                              ),
                              onPressed: () {
                                _searchCtrl.clear();
                                notifier.setSearch('');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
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
                          color: _primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.allBranches) ...[
                const SizedBox(width: 12),
                BranchFilterDropdown(
                  width: 220,
                  label: 'Branch',
                  allLabel: 'All Branches',
                  options: branchNames,
                  value: state.filters['branch_id'] as String?,
                  onChanged: (v) {
                    setState(() => _selected = null);
                    notifier.setFilters({'branch_id': v});
                  },
                ),
              ],
              const SizedBox(width: 12),
              StockFilterDropdown(
                label: 'Category',
                options: options.categories,
                value: state.filters['category_id'] as String?,
                onChanged: (v) => notifier.setFilters({'category_id': v}),
              ),
              const SizedBox(width: 12),
              StockFilterDropdown(
                label: 'Type',
                options: options.types,
                value: state.filters['type_id'] as String?,
                onChanged: (v) => notifier.setFilters({'type_id': v}),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Row 2: stock level chips (left), Clear + Print (right).
          Row(
            children: [
              StockLevelFilter(
                level: state.filters['stock_level'] as String?,
                lowCount: stats.lowCount,
                outCount: stats.outCount,
                onChanged: (v) => notifier.setFilters({'stock_level': v}),
              ),
              const Spacer(),
              if (hasFilters)
                OutlinedButton.icon(
                  onPressed: () {
                    _searchCtrl.clear();
                    notifier.setSearch('');
                    notifier.setFilters({
                      'branch_id': null,
                      'category_id': null,
                      'type_id': null,
                      'brand_id': null,
                      'size_id': null,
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
              const SizedBox(width: 10),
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
                        color: _primary,
                      ),
                label: const Text('Print'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primary,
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
            ],
          ),
        ],

        const SizedBox(height: 14),
      ],
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: isMobile
          ? _buildMobileList(state, notifier, stats, top)
          : Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ...top,

                      // ── Table ─────────────────────────────────────────────────────
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE7E9F0)),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Column(
                              children: [
                                // Table Header
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 13,
                                  ),
                                  color: _primary,
                                  child: Row(
                                    children: [
                                      const Expanded(flex: 1, child: _TH('#')),
                                      if (widget.allBranches)
                                        const Expanded(
                                          flex: 3,
                                          child: _TH('Branch'),
                                        ),
                                      const Expanded(
                                        flex: 3,
                                        child: _TH('Barcode'),
                                      ),
                                      const Expanded(
                                        flex: 3,
                                        child: _TH('Article'),
                                      ),
                                      const Expanded(
                                        flex: 2,
                                        child: _TH('Size'),
                                      ),
                                      const Expanded(
                                        flex: 2,
                                        child: _TH('Color'),
                                      ),
                                      const Expanded(
                                        flex: 2,
                                        child: _TH('Category'),
                                      ),
                                      const Expanded(
                                        flex: 2,
                                        child: _TH('Type'),
                                      ),
                                      const Expanded(
                                        flex: 2,
                                        child: _TH('Stock'),
                                      ),
                                      if (widget.allBranches)
                                        const Expanded(
                                          flex: 3,
                                          child: _TH('Purchase Price'),
                                        ),
                                      const Expanded(
                                        flex: 2,
                                        child: _TH('Sale Price'),
                                      ),
                                      const Expanded(
                                        flex: 2,
                                        child: _TH('Discount'),
                                      ),
                                      if (widget.allBranches)
                                        const SizedBox(
                                          width: 44,
                                          child: _TH('Edit'),
                                        ),
                                    ],
                                  ),
                                ),
                                // Table Body
                                Expanded(
                                  child: PaginatedListView<_Grp>(
                                    state: _groupedState(state),
                                    padding: EdgeInsets.zero,
                                    onLoadMore: notifier.loadMore,
                                    onRefresh: () async => _refresh(),
                                    emptyState: _EmptyView(
                                      isSearch: state.search.isNotEmpty,
                                    ),
                                    separatorBuilder: (_, __) => const Divider(
                                      height: 1,
                                      color: Color(0xFFEEF0F6),
                                    ),
                                    itemBuilder: (_, item, i) => _StockRow(
                                      item: item,
                                      branchName: widget.allBranches
                                          ? branchNames[item.first.branchId] ??
                                                '—'
                                          : null,
                                      index: i,
                                      onTap: () =>
                                          _open(item.first, false, state.rows),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_selected != null)
                  StockSizesOverlay<BranchStockModel>(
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

// ── Stock Row ─────────────────────────────────────────────────────────────────

class _StockRow extends StatelessWidget {
  final _Grp item;
  final int index;
  final VoidCallback onTap;
  final String? branchName;

  const _StockRow({
    this.branchName,
    required this.item,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            // #
            Expanded(
              flex: 1,
              child: Text(
                '${index + 1}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF8A8FA3),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (branchName != null)
              Expanded(
                flex: 3,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF0FA),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      branchName!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF30365E),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            // Barcode
            Expanded(
              flex: 3,
              child: Text(
                item.barcodeLabel,
                style: const TextStyle(
                  fontSize: 11,
                  fontFamily: 'monospace',
                  color: Color(0xFF5A5F73),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Article
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      item.first.productName ?? '—',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A1A2E),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  B1g1StockBadge(variants: item.variants),
                ],
              ),
            ),
            // Size
            Expanded(
              flex: 2,
              child: Text(
                item.sizesLabel,
                style: const TextStyle(fontSize: 12, color: Color(0xFF5A5F73)),
              ),
            ),
            // Color
            Expanded(
              flex: 2,
              child: Text(
                item.first.colorName ?? '—',
                style: const TextStyle(fontSize: 12, color: Color(0xFF5A5F73)),
              ),
            ),
            // Category
            Expanded(
              flex: 2,
              child: Text(
                item.first.categoryName ?? '—',
                style: const TextStyle(fontSize: 12, color: Color(0xFF5A5F73)),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Type
            Expanded(
              flex: 2,
              child: Text(
                item.first.typeName ?? '—',
                style: const TextStyle(fontSize: 12, color: Color(0xFF5A5F73)),
                overflow: TextOverflow.ellipsis,
              ),
            ),

            // Stock
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _StockPill(qty: item.qty),
              ),
            ),

            // Purchase Price (head office only)
            if (branchName != null)
              Expanded(
                flex: 3,
                child: Text(
                  'PKR ${item.purchaseText}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF5A5F73),
                  ),
                ),
              ),

            // Sale Price
            Expanded(
              flex: 2,
              child: Text(
                'PKR ${item.priceText}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.green.shade700,
                ),
              ),
            ),

            // Discount
            Expanded(
              flex: 2,
              child: Text(
                item.hasDiscount ? item.discountText : '—',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.orange.shade800,
                ),
              ),
            ),
            // Head office: sizes panel kholta hai jahan har size ka Edit hai.
            if (branchName != null)
              SizedBox(
                width: 44,
                height: 20,
                child: IconButton(
                  tooltip: 'Edit stock',
                  padding: EdgeInsets.zero,
                  onPressed: onTap,
                  icon: const AppIcon(
                    AppIcons.editOutlined,
                    size: 16,
                    color: AppColors.lightPrimary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Stock Card (phone layout) ─────────────────────────────────────────────────

class _StockCard extends StatelessWidget {
  final _Grp item;
  final VoidCallback onTap;
  final String? branchName;
  const _StockCard({required this.item, required this.onTap, this.branchName});

  @override
  Widget build(BuildContext context) {
    final low = item.qty < 5;
    final detail = [
      ?branchName,
      item.sizesLabel,
      item.first.colorName,
    ].whereType<String>().join(' · ');
    final group = [
      item.first.categoryName,
      item.first.typeName,
    ].whereType<String>().join(' · ');
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E9F0)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.first.productName ?? '—',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1A1A2E),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      B1g1StockBadge(variants: item.variants),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.barcodeLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: Color(0xFF8A8FA3),
                    ),
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF5A5F73),
                      ),
                    ),
                  ],
                  if (group.isNotEmpty)
                    Text(
                      group,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF8A8FA3),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (low ? Colors.orange : Colors.green).withValues(
                      alpha: 0.12,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Stock ${item.qty}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: low
                          ? Colors.orange.shade800
                          : Colors.green.shade700,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                if (branchName != null) ...[
                  Text(
                    'Purchase PKR ${item.purchaseText}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF5A5F73),
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  'PKR ${item.priceText}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.green.shade700,
                  ),
                ),
                if (item.hasDiscount)
                  Text(
                    '${item.discountText} off',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.orange.shade800,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One list row = every size of an article (same product, color, brand,
/// category and type) rolled together.
class _Grp {
  final StockGroup<BranchStockModel> group;
  const _Grp(this.group);

  List<BranchStockModel> get _items => group.items;
  BranchStockModel get first => group.first;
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
  String get sizesLabel =>
      _items.length == 1 ? (first.sizeName ?? '—') : '${_items.length} sizes';
  String get barcodeLabel =>
      _items.length == 1 ? first.barcode : '${_items.length} barcodes';
  String get priceText =>
      sameOrRange(_items.map((i) => i.salePrice), (v) => v.toStringAsFixed(0));
  String get purchaseText => sameOrRange(
    _items.map((i) => i.purchasePrice),
    (v) => v.toStringAsFixed(0),
  );
  bool get hasDiscount => _items.any((i) => i.discount > 0);
  String get discountText => sameOrRange(
    _items.map((i) => i.discount),
    (v) => '${v.toStringAsFixed(0)}%',
  );
}

// ── Summary Card ──────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final String icon;
  final Color color;

  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E9F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(9),
              ),
              child: AppIcon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF8A8FA3),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Table Header Cell ─────────────────────────────────────────────────────────

/// Stock qty ka rang-dar badge: 0 laal, kam (<5) narangi, baqi sabz.
class _StockPill extends StatelessWidget {
  final int qty;
  const _StockPill({required this.qty});

  @override
  Widget build(BuildContext context) {
    final Color c = qty <= 0
        ? Colors.red.shade600
        : qty < 5
        ? Colors.orange.shade800
        : Colors.green.shade700;
    return Container(
      constraints: const BoxConstraints(minWidth: 34),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$qty',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c),
      ),
    );
  }
}

class _TH extends StatelessWidget {
  final String text;
  const _TH(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Colors.white,
        letterSpacing: 0.3,
      ),
    );
  }
}

// ── Empty View ────────────────────────────────────────────────────────────────

class _EmptyView extends StatelessWidget {
  final bool isSearch;
  const _EmptyView({required this.isSearch});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Color(0xFFF0F4FF),
              shape: BoxShape.circle,
            ),
            child: AppIcon(
              isSearch
                  ? AppIcons.searchOffOutlined
                  : AppIcons.inventory2Outlined,
              size: 48,
              color: Colors.grey.shade300,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isSearch ? 'No results found' : 'No stock in branch inventory',
            style: const TextStyle(
              color: Color(0xFF8A8FA3),
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (isSearch) ...[
            const SizedBox(height: 6),
            const Text(
              'Try searching with different keywords',
              style: TextStyle(color: Color(0xFFB0B5C8), fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
