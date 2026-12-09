class BranchOverviewData {
  final int totalArticles;
  final double todaySale;
  final int totalSalesman;
  final double todayExpense;

  /// Aaj ke din ka target (admin ne din-wise set kiya) — 0 = target set nahi.
  final double todayTarget;

  const BranchOverviewData({
    this.totalArticles = 0,
    this.todaySale = 0,
    this.totalSalesman = 0,
    this.todayExpense = 0,
    this.todayTarget = 0,
  });
}
