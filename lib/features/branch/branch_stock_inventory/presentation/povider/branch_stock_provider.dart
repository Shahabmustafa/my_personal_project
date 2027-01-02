import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/service/realtime/table_changes_provider.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../../core/pagination/pagination.dart';
import '../../../shared/current_branch_provider.dart';
import '../../../../superadmin/branch/presentation/providers/branch_provider.dart';
import '../../data/datasource/branch_stock_datasource.dart';
import '../../data/model/branch_stock_model.dart';
import '../../data/repository/branch_stock_repository.dart';

// ── Infrastructure ────────────────────────────────────────────────────────
final branchStockDatasourceProvider = Provider<BranchStockDatasource>(
  (ref) => BranchStockDatasource(Supabase.instance.client),
);

final branchStockRepositoryProvider = Provider<BranchStockRepository>(
  (ref) => BranchStockRepository(ref.read(branchStockDatasourceProvider)),
);

/// Realtime tick for ONE branch's stock (server-side `branch_id` filter).
StreamProvider<int> branchStockChangesProvider(String branchId) =>
    filteredTableChangesProvider((
      table: 'branch_stock_inventory',
      column: 'branch_id',
      value: branchId,
    ));

// ── Server-paginated branch stock list ────────────────────────────────────
class BranchStockNotifier extends PaginatedListNotifier<BranchStockModel> {
  final BranchStockRepository _repo;
  final String _branchId;
  final BranchStockView _view;

  BranchStockNotifier(
    this._repo,
    this._branchId, [
    this._view = BranchStockView.all,
  ]);

  @override
  Future<PageResult<BranchStockModel>> fetchPage(PageRequest request) =>
      _repo.fetchStockPage(request, branchId: _branchId, view: _view);
}

StateNotifierProvider<BranchStockNotifier, PaginatedListState<BranchStockModel>>
_stockProviderFor(BranchStockView view) =>
    StateNotifierProvider<
      BranchStockNotifier,
      PaginatedListState<BranchStockModel>
    >((ref) {
      final branchId = ref.watch(currentBranchIdProvider);
      final notifier = BranchStockNotifier(
        ref.read(branchStockRepositoryProvider),
        branchId,
        view,
      );
      // Realtime — sale, return, exchange, claim, transfer ya assign
      // accept se quantity badalte hi list update (bina Refresh).
      // Sirf apni branch ke events (doosri branches ki sale se reload nahi).
      ref.listen(
        branchStockChangesProvider(branchId),
        (_, _) => notifier.reloadLoaded(),
      );
      return notifier;
    });

final branchStockProvider = _stockProviderFor(BranchStockView.all);
final branchB1g1StockProvider = _stockProviderFor(BranchStockView.b1g1);
final branchDiscountStockProvider = _stockProviderFor(BranchStockView.discount);

StateNotifierProvider<BranchStockNotifier, PaginatedListState<BranchStockModel>>
branchStockProviderFor(BranchStockView view) => switch (view) {
  BranchStockView.all => branchStockProvider,
  BranchStockView.b1g1 => branchB1g1StockProvider,
  BranchStockView.discount => branchDiscountStockProvider,
};

// ── Head office: saari branches ka stock ──────────────────────────────────
final allBranchStockProvider =
    StateNotifierProvider<
      BranchStockNotifier,
      PaginatedListState<BranchStockModel>
    >((ref) {
      final notifier = BranchStockNotifier(
        ref.read(branchStockRepositoryProvider),
        BranchStockDatasource.allBranchesId,
      );
      ref.listen(
        tableChangesProvider('branch_stock_inventory'),
        (_, _) => notifier.reloadLoaded(),
      );
      return notifier;
    });

// ── Aggregate stats (server-side RPC) ─────────────────────────────────────
class BranchStockStats {
  final int totalProducts;
  final int totalQuantity;
  final double totalSalePrice;
  final double totalPurchasePrice;
  final int lowStockCount;

  /// Poore branch stock mein 1–4 pairs / 0 pairs wale SKUs (filter se aazad).
  final int lowCount;
  final int outCount;
  const BranchStockStats({
    this.totalProducts = 0,
    this.totalQuantity = 0,
    this.totalSalePrice = 0,
    this.totalPurchasePrice = 0,
    this.lowStockCount = 0,
    this.lowCount = 0,
    this.outCount = 0,
  });
}

final branchStockStatsProvider = FutureProvider.autoDispose<BranchStockStats>((
  ref,
) async {
  final bid = ref.watch(currentBranchIdProvider);
  ref.watch(branchStockChangesProvider(bid));
  if (bid.isEmpty) return const BranchStockStats();
  // Low / Out of Stock button aur dropdown filters lagein to cards bhi unhi
  // filters ke totals.
  final f = ref.watch(branchStockProvider.select((s) => s.filters));
  return _branchStats(bid, f);
});

/// Head office cards — chuni hui branch, warna saari branches ka jor.
final allBranchStockStatsProvider =
    FutureProvider.autoDispose<BranchStockStats>((ref) async {
      ref.watch(tableChangesProvider('branch_stock_inventory'));
      final f = ref.watch(allBranchStockProvider.select((s) => s.filters));
      final selected = f['branch_id'] as String?;
      final ids = selected != null
          ? [selected]
          : [for (final b in ref.watch(branchProvider).branches) b.id];
      final all = await Future.wait([
        for (final id in ids) _branchStats(id, f),
      ]);
      int sum(int Function(BranchStockStats) of) =>
          all.fold(0, (a, s) => a + of(s));
      return BranchStockStats(
        totalProducts: sum((s) => s.totalProducts),
        totalQuantity: sum((s) => s.totalQuantity),
        totalSalePrice: all.fold(0.0, (a, s) => a + s.totalSalePrice),
        totalPurchasePrice: all.fold(0.0, (a, s) => a + s.totalPurchasePrice),
        lowStockCount: sum((s) => s.lowStockCount),
        lowCount: sum((s) => s.lowCount),
        outCount: sum((s) => s.outCount),
      );
    });

Future<BranchStockStats> _branchStats(
  String bid,
  Map<String, Object?> f,
) async {
  final res = await Supabase.instance.client.rpc(
    'branch_stock_stats',
    params: {
      'p_branch_id': bid,
      'p_level': f['stock_level'],
      'p_category_id': f['category_id'],
      'p_type_id': f['type_id'],
      'p_brand_id': f['brand_id'],
      'p_size_id': f['size_id'],
    },
  );
  final j = (res as Map).cast<String, dynamic>();
  return BranchStockStats(
    totalProducts: (j['total_skus'] as num?)?.toInt() ?? 0,
    totalQuantity: (j['total_qty'] as num?)?.toInt() ?? 0,
    totalSalePrice: (j['total_value'] as num?)?.toDouble() ?? 0,
    totalPurchasePrice: (j['total_purchase_value'] as num?)?.toDouble() ?? 0,
    lowStockCount: (j['low_stock_count'] as num?)?.toInt() ?? 0,
    lowCount: (j['low_count'] as num?)?.toInt() ?? 0,
    outCount: (j['out_count'] as num?)?.toInt() ?? 0,
  );
}

/// Buy 1 Get 1 / Discount screen ke cards — us view ke saare stock ka total.
final branchViewStatsProvider = FutureProvider.autoDispose
    .family<BranchStockStats, BranchStockView>((ref, view) async {
      final bid = ref.watch(currentBranchIdProvider);
      ref.watch(branchStockChangesProvider(bid));
      if (bid.isEmpty) return const BranchStockStats();
      final rows = await ref
          .read(branchStockRepositoryProvider)
          .fetchQtyPrice(bid, view);
      var qty = 0, low = 0, out = 0;
      var value = 0.0;
      for (final r in rows) {
        qty += r.quantity;
        value += r.quantity * r.salePrice;
        if (r.quantity <= 0) {
          out++;
        } else if (r.quantity < 5) {
          low++;
        }
      }
      return BranchStockStats(
        totalProducts: rows.length,
        totalQuantity: qty,
        totalSalePrice: value,
        lowStockCount: low + out,
        lowCount: low,
        outCount: out,
      );
    });
