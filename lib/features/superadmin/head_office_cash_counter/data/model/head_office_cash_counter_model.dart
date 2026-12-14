class HeadOfficeCashCounterModel {
  final String id;
  final DateTime counterDate;
  final double netAmount;
  final double totalPurchase;
  final double totalReturnPurchase;
  final double expense;

  /// Us din employees ko pay ki gayi salary.
  final double salaryPayment;

  /// Us din branches ki taraf se bheji gayi (accepted) payments.
  final double branchPayments;

  /// Admin ne manually cash counter mein add / nikala.
  final double cashIn;
  final double cashOut;

  const HeadOfficeCashCounterModel({
    required this.id,
    required this.counterDate,
    this.netAmount = 0,
    this.totalPurchase = 0,
    this.totalReturnPurchase = 0,
    this.expense = 0,
    this.salaryPayment = 0,
    this.branchPayments = 0,
    this.cashIn = 0,
    this.cashOut = 0,
  });

  HeadOfficeCashCounterModel withDayTotals(
          {double branchPayments = 0}) =>
      HeadOfficeCashCounterModel(
        id: id,
        counterDate: counterDate,
        netAmount: netAmount,
        totalPurchase: totalPurchase,
        totalReturnPurchase: totalReturnPurchase,
        expense: expense,
        salaryPayment: salaryPayment,
        branchPayments: branchPayments,
        cashIn: cashIn,
        cashOut: cashOut,
      );

  static double toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  factory HeadOfficeCashCounterModel.fromJson(Map<String, dynamic> json) {
    return HeadOfficeCashCounterModel(
      id: json['id']?.toString() ?? '',
      counterDate: json['counter_date'] != null
          ? DateTime.tryParse(json['counter_date'].toString()) ??
              DateTime.now()
          : DateTime.now(),
      netAmount: toDouble(json['net_amount']),
      totalPurchase: toDouble(json['total_purchase']),
      totalReturnPurchase: toDouble(json['total_return_purchase']),
      expense: toDouble(json['expense']),
      salaryPayment: toDouble(json['salary_payment']),
      cashIn: toDouble(json['cash_in']),
      cashOut: toDouble(json['cash_out']),
    );
  }
}
