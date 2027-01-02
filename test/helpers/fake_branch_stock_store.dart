import 'package:safishoe_app/features/branch/branch_stock_inventory/data/model/branch_stock_model.dart';
import 'package:safishoe_app/features/branch/branch_stock_inventory/presentation/povider/branch_stock_store.dart';

/// Test double for [BranchStockStore]: serves a fixed (mutable) list and never
/// touches Supabase / realtime. Mutate [source] then `invalidate` the
/// provider to simulate "another counter sold stock".
class FakeBranchStockStore extends BranchStockStore {
  FakeBranchStockStore(this.source);

  final List<BranchStockModel> source;

  @override
  Future<List<BranchStockModel>> build() async => List.of(source);

  @override
  List<BranchStockModel> get currentRows => List.of(source);

  @override
  Future<void> refreshRows(Iterable<String> ids) async {}
}
