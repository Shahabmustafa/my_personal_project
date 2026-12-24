import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../data/model/sale_summary_totals.dart';
import '../../data/model/sale_transaction_row.dart';
import '../../data/repository/sale_report_repository.dart';
import 'sale_report_providers.dart' show saleReportRepositoryProvider;
import 'package:safishoe_app/core/utils/error_text.dart';

class SaleSummaryState {
  final SaleSummaryTotals totals;
  final List<SaleTransactionRow> transactions;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? branchId;

  /// employee_salary.id — null = saare salesman.
  final String? salesmanId;

  /// null = All; 'sale' | 'return' | 'exchange' = sirf wahi type.
  final String? typeFilter;
  final int page;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;

  const SaleSummaryState({
    this.totals = const SaleSummaryTotals(),
    this.transactions = const [],
    this.startDate,
    this.endDate,
    this.branchId,
    this.salesmanId,
    this.typeFilter,
    this.page = 1,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
  });

  static const pageSize = 50;

  bool get hasFilter => startDate != null || endDate != null;

  int get totalCount => switch (typeFilter) {
        'sale' => totals.invoiceCount,
        'return' => totals.returnCount,
        'exchange' => totals.exchangeCount,
        _ => totals.invoiceCount + totals.returnCount + totals.exchangeCount,
      };
  bool get hasMore => transactions.length < totalCount;
  int get totalPages => totalCount == 0 ? 1 : ((totalCount - 1) ~/ pageSize) + 1;

  SaleSummaryState copyWith({
    SaleSummaryTotals? totals,
    List<SaleTransactionRow>? transactions,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    String? branchId,
    bool clearBranchId = false,
    String? salesmanId,
    bool clearSalesmanId = false,
    String? typeFilter,
    bool clearTypeFilter = false,
    int? page,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
  }) =>
      SaleSummaryState(
        totals: totals ?? this.totals,
        transactions: transactions ?? this.transactions,
        startDate: clearStartDate ? null : startDate ?? this.startDate,
        endDate: clearEndDate ? null : endDate ?? this.endDate,
        branchId: clearBranchId ? null : branchId ?? this.branchId,
        salesmanId: clearSalesmanId ? null : salesmanId ?? this.salesmanId,
        typeFilter: clearTypeFilter ? null : typeFilter ?? this.typeFilter,
        page: page ?? this.page,
        isLoading: isLoading ?? this.isLoading,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        error: clearError ? null : error ?? this.error,
      );
}

/// Sale Summary screen ke top cards drive karta hai — Total Sale, Total
/// Return, Exchange Change, Net Total Sale — optional date-range + branch
/// filter ke sath.
class SaleSummaryNotifier extends StateNotifier<SaleSummaryState> {
  final SaleReportRepository _repo;
  /// Default aaj ka din — pehli load par sirf aaj ke invoices dikhte hain;
  /// filter clear karne par poora data.
  SaleSummaryNotifier(this._repo)
      : super(SaleSummaryState(startDate: _today(), endDate: _today())) {
    load();
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Filter badalne ya refresh par: totals + pehla page.
  int _loadSeq = 0;

  Future<void> load() async {
    // Purani (stale) load ka result naye filter ke data ko overwrite na kare.
    final seq = ++_loadSeq;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final totals = await _repo.getSummaryTotals(
        startDate: state.startDate,
        endDate: state.endDate,
        branchId: state.branchId,
        salesmanId: state.salesmanId,
      );
      if (seq != _loadSeq) return;
      state = state.copyWith(totals: totals);
      final rows = await _fetchPage(1);
      if (seq != _loadSeq) return;
      state = state.copyWith(transactions: rows, page: 1, isLoading: false);
    } catch (e) {
      if (seq != _loadSeq) return;
      state = state.copyWith(isLoading: false, error: friendlyError(e));
    }
  }

  Future<List<SaleTransactionRow>> _fetchPage(int page) => _repo.getTransactionsPage(
        startDate: state.startDate,
        endDate: state.endDate,
        branchId: state.branchId,
        type: state.typeFilter,
        salesmanId: state.salesmanId,
        page: page,
        pageSize: SaleSummaryState.pageSize,
      );

  /// Scroll neeche pahunchne par agla page append karta hai.
  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    final next = state.page + 1;
    state = state.copyWith(isLoadingMore: true);
    try {
      final rows = await _fetchPage(next);
      state = state.copyWith(
        transactions: [...state.transactions, ...rows],
        page: next,
        isLoadingMore: false,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  void applyDateRange(DateTime? start, DateTime? end) {
    state = state.copyWith(
      startDate: start,
      clearStartDate: start == null,
      endDate: end,
      clearEndDate: end == null,
      page: 1,
    );
    load();
  }

  void clearDateRange() {
    state = state.copyWith(clearStartDate: true, clearEndDate: true, page: 1);
    load();
  }

  void setType(String? type) {
    final none = type == null || type.isEmpty;
    state = state.copyWith(
      typeFilter: none ? null : type,
      clearTypeFilter: none,
      page: 1,
    );
    load();
  }

  void setSalesman(String? id) {
    state = state.copyWith(
      salesmanId: id,
      clearSalesmanId: id == null || id.isEmpty,
      page: 1,
    );
    load();
  }

  void setBranch(String? branchId) {
    state = state.copyWith(
      branchId: branchId,
      // Branch badalne par purana salesman us branch ka nahi bhi ho sakta.
      clearSalesmanId: true,
      clearBranchId: branchId == null || branchId.isEmpty,
      page: 1,
    );
    load();
  }
}

final saleSummaryProvider = StateNotifierProvider<SaleSummaryNotifier, SaleSummaryState>(
  (ref) => SaleSummaryNotifier(ref.read(saleReportRepositoryProvider)),
);

/// Salesman Sale Report ka apna alag state (Sale Summary ke filters se
/// alag), taake dono screens ek doosre ke date/salesman na badlein.
final salesmanSaleProvider = StateNotifierProvider<SaleSummaryNotifier, SaleSummaryState>(
  (ref) => SaleSummaryNotifier(ref.read(saleReportRepositoryProvider)),
);

/// Salesman dropdown ke options — branch (null = sab) ke hisab se.
final salesmanOptionsProvider =
    FutureProvider.autoDispose.family<Map<String, String>, String?>(
  (ref, branchId) =>
      ref.read(saleReportRepositoryProvider).getSalesmanOptions(branchId),
);
