import '../datasource/branch_overview_datasource.dart';
import '../model/branch_overview_model.dart';

class BranchOverviewRepository {
  final BranchOverviewDatasource _datasource;
  BranchOverviewRepository(this._datasource);

  Future<BranchOverviewData> getOverview(
    String branchId, {
    String? counterId,
  }) async {
    final results = await Future.wait([
      _datasource.fetchArticleCount(branchId),
      _datasource.fetchSalesmanCount(branchId),
    ]);
    final counter = await _datasource.fetchTodayCounter(
      branchId,
      counterId: counterId,
    );
    final todayTarget = await _datasource.fetchTodayTarget(branchId);

    return BranchOverviewData(
      totalArticles: results[0],
      totalSalesman: results[1],
      todaySale: counter.todaySale,
      todayExpense: counter.todayExpense,
      todayTarget: todayTarget,
    );
  }
}
