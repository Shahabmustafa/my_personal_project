import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/service/realtime/table_changes_provider.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../../core/pagination/pagination.dart';
import '../../data/datasource/stock_inventory_datasource.dart';
import '../../data/model/stock_inventory_model.dart';
import '../../data/repository/stock_inventory_repository.dart';
import 'package:safishoe_app/core/utils/error_text.dart';

// ── Infrastructure ────────────────────────────────────────────────────────
final stockInventoryDatasourceProvider = Provider<StockInventoryDatasource>(
  (ref) => StockInventoryDatasource(Supabase.instance.client),
);

final stockInventoryRepositoryProvider = Provider<StockInventoryRepository>(
  (ref) => StockInventoryRepository(ref.read(stockInventoryDatasourceProvider)),
);

// ── Server-paginated stock list (head office) ─────────────────────────────
class HeadOfficeStockNotifier
    extends PaginatedListNotifier<StockInventoryModel> {
  final StockInventoryRepository _repo;
  HeadOfficeStockNotifier(this._repo) : super(pageSize: pageSize);

  /// Screen page-by-page dikhata hai (infinite scroll nahi) — 100 per page.
  static const pageSize = 100;

  int get totalPages => state.totalCount <= 0
      ? 1
      : ((state.totalCount - 1) ~/ state.pageSize) + 1;

  @override
  Future<PageResult<StockInventoryModel>> fetchPage(PageRequest request) =>
      _repo.fetchStockPage(request);

  /// Usi page ko chupchaap dobara laata hai (spinner/page reset ke baghair) —
  /// realtime change aane par.
  Future<void> reloadCurrentPage() async {
    if (state.isFirstLoad) return;
    try {
      final result = await fetchPage(
        state.requestFor(state.page, withCount: true),
      );
      state = state.copyWith(
        rows: result.rows,
        totalCount: result.totalCount < 0
            ? state.totalCount
            : result.totalCount,
      );
    } catch (_) {
      // Agli change ya manual Refresh par phir try hoga.
    }
  }

  /// [page] ki rows load kar ke purani rows replace karta hai.
  Future<void> goToPage(int page) async {
    final target = page.clamp(1, totalPages);
    if (target == state.page && !state.isFirstLoad) return;
    state = state.copyWith(isFirstLoad: true, clearError: true);
    try {
      final result = await fetchPage(
        state.requestFor(target, withCount: false),
      );
      state = state.copyWith(
        rows: result.rows,
        page: target,
        isFirstLoad: false,
      );
    } catch (e) {
      state = state.copyWith(isFirstLoad: false, error: friendlyError(e));
    }
  }
}

final headOfficeStockProvider =
    StateNotifierProvider<
      HeadOfficeStockNotifier,
      PaginatedListState<StockInventoryModel>
    >((ref) {
      final notifier = HeadOfficeStockNotifier(
        ref.read(stockInventoryRepositoryProvider),
      );
      // Realtime — assign stock / purchase / return se quantity badalte hi
      // list update. Ek assignment kai rows badalta hai, is liye thoda ruk kar
      // ek hi baar reload.
      Timer? debounce;
      ref.listen(tableChangesProvider('stock_inventory'), (_, _) {
        debounce?.cancel();
        debounce = Timer(
          const Duration(milliseconds: 400),
          notifier.reloadCurrentPage,
        );
      });
      ref.onDispose(() => debounce?.cancel());
      return notifier;
    });

class HeadOfficeStockStats {
  final int totalSkus;

  /// Alag products (articles) ki ginti.
  final int totalArticles;
  final int totalQty;

  /// Sale price × quantity.
  final double totalValue;

  /// Purchase price × quantity.
  final double totalPurchaseValue;
  final int lowStockCount;

  /// Poore stock mein 1–4 pairs / 0 pairs wale SKUs (filter se aazad).
  final int lowCount;
  final int outCount;
  const HeadOfficeStockStats({
    this.totalSkus = 0,
    this.totalArticles = 0,
    this.totalQty = 0,
    this.totalValue = 0,
    this.totalPurchaseValue = 0,
    this.lowStockCount = 0,
    this.lowCount = 0,
    this.outCount = 0,
  });
}

final headOfficeStockStatsProvider =
    FutureProvider.autoDispose<HeadOfficeStockStats>((ref) async {
      // Realtime — stock badalte hi cards ke totals bhi dobara.
      ref.watch(tableChangesProvider('stock_inventory'));
      // Low / Out of Stock button aur dropdown filters lagein to cards bhi unhi
      // filters ke totals.
      final f = ref.watch(headOfficeStockProvider.select((s) => s.filters));
      final res = await Supabase.instance.client.rpc(
        'head_office_stock_stats',
        params: {
          'p_level': f['stock_level'],
          'p_category_id': f['category_id'],
          'p_type_id': f['type_id'],
          'p_brand_id': f['brand_id'],
          'p_size_id': f['size_id'],
        },
      );
      final j = (res as Map).cast<String, dynamic>();
      return HeadOfficeStockStats(
        totalSkus: (j['total_skus'] as num?)?.toInt() ?? 0,
        totalArticles: (j['total_articles'] as num?)?.toInt() ?? 0,
        totalQty: (j['total_qty'] as num?)?.toInt() ?? 0,
        totalValue: (j['total_value'] as num?)?.toDouble() ?? 0,
        totalPurchaseValue:
            (j['total_purchase_value'] as num?)?.toDouble() ?? 0,
        lowStockCount: (j['low_stock_count'] as num?)?.toInt() ?? 0,
        lowCount: (j['low_count'] as num?)?.toInt() ?? 0,
        outCount: (j['out_count'] as num?)?.toInt() ?? 0,
      );
    });

// ── Add action helper ────────────────────────────────────────────────────
final headOfficeStockActionsProvider = Provider<HeadOfficeStockActions>(
  (ref) => HeadOfficeStockActions(ref.read(stockInventoryRepositoryProvider)),
);

class HeadOfficeStockActions {
  final StockInventoryRepository _repo;
  HeadOfficeStockActions(this._repo);

  /// Returns (error message or null, skipped duplicate labels, rows added).
  Future<
    ({String? error, List<String> skipped, List<StockInventoryModel> added})
  >
  addBatchStock(List<StockInventoryModel> stocks) async {
    try {
      final toInsert = <StockInventoryModel>[];
      final skipped = <String>[];

      for (final s in stocks) {
        if (await _repo.barcodeExists(s.barcode)) {
          skipped.add('Barcode ${s.barcode} already exists');
          continue;
        }
        final skuEx = await _repo.skuExists(
          productId: s.productId,
          sizeId: s.sizeId,
          brandId: s.brandId,
          companyId: s.companyId,
          colorId: s.colorId,
          categoryId: s.categoryId,
          typeId: s.typeId,
        );
        if (skuEx) {
          skipped.add('SKU combination already exists');
          continue;
        }
        toInsert.add(s);
      }

      var added = <StockInventoryModel>[];
      if (toInsert.isNotEmpty) {
        added = await _repo.addBatchStock(toInsert);
      }
      return (error: null, skipped: skipped, added: added);
    } catch (e) {
      return (
        error: friendlyError(e),
        skipped: <String>[],
        added: <StockInventoryModel>[],
      );
    }
  }

  Future<String?> updateQuantity(String stockId, int qty) async {
    try {
      await _repo.updateQuantity(stockId, qty);
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<({String? error, int branches})> applyArticleDiscount(
    String productId,
    double discount,
  ) async {
    try {
      final n = await _repo.applyArticleDiscount(productId, discount);
      return (error: null, branches: n);
    } catch (e) {
      return (error: friendlyError(e), branches: 0);
    }
  }

  Future<String?> updateAttributes({
    required String stockId,
    required String sizeId,
    required String colorId,
    required String brandId,
    required String categoryId,
    required String typeId,
    String? companyId,
  }) async {
    try {
      await _repo.updateAttributes(
        stockId: stockId,
        sizeId: sizeId,
        colorId: colorId,
        brandId: brandId,
        categoryId: categoryId,
        typeId: typeId,
        companyId: companyId,
      );
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<String?> deleteStock(String stockId) async {
    try {
      await _repo.deleteStock(stockId);
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }
}
