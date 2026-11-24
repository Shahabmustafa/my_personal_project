double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

/// `employee_salary_pay_list` ki ek row — ek employee ka ek mahine ka hisaab.
class SalaryPayRow {
  final String employeeSalaryId;
  final String userId;
  final String username;
  final String role;
  final String branchId;
  final String branchName;
  final double salary;
  final double commissionPercent;
  final double totalSales;
  final double totalSalesReturn;
  final double commission;
  final int pairsSold;
  final int pairsReturned;
  final double pairRate;
  final double pairAmount;

  /// Branch target Accept ho chuka — pair incentive total mein shamil hai.
  final bool pairApproved;
  final double total;
  final bool paid;
  final DateTime? paidAt;

  const SalaryPayRow({
    required this.employeeSalaryId,
    required this.userId,
    required this.username,
    required this.role,
    required this.branchId,
    required this.branchName,
    required this.salary,
    required this.commissionPercent,
    required this.totalSales,
    required this.totalSalesReturn,
    required this.commission,
    required this.pairsSold,
    required this.pairsReturned,
    required this.pairRate,
    required this.pairAmount,
    required this.pairApproved,
    required this.total,
    required this.paid,
    this.paidAt,
  });

  double get netSale => totalSales - totalSalesReturn;
  int get netPairs => pairsSold - pairsReturned;

  /// Total mein jo pair amount asal mein judi hai (approve na ho to 0).
  double get pairPayable => pairApproved ? pairAmount : 0;

  /// Pair amount bana hai magar branch target abhi Accept nahi hua.
  bool get pairPending => !paid && !pairApproved && pairAmount > 0;

  factory SalaryPayRow.fromMap(Map<String, dynamic> m) => SalaryPayRow(
        employeeSalaryId: m['employee_salary_id'] as String,
        userId: m['user_id'] as String,
        username: m['username'] as String? ?? '',
        role: m['role'] as String? ?? '',
        branchId: m['branch_id'] as String,
        branchName: m['branch_name'] as String? ?? '',
        salary: _d(m['salary']),
        commissionPercent: _d(m['commission_percent']),
        totalSales: _d(m['total_sales']),
        totalSalesReturn: _d(m['total_sales_return']),
        commission: _d(m['commission']),
        pairsSold: (m['pairs_sold'] as num? ?? 0).toInt(),
        pairsReturned: (m['pairs_returned'] as num? ?? 0).toInt(),
        pairRate: _d(m['pair_rate']),
        pairAmount: _d(m['pair_amount']),
        pairApproved: m['pair_approved'] == true,
        total: _d(m['total']),
        paid: m['paid'] == true,
        paidAt: m['paid_at'] == null
            ? null
            : DateTime.parse(m['paid_at'] as String).toLocal(),
      );
}
