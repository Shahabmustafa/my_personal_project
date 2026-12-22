class ExpenseEntryModel {
  final String id;
  final String branchId;
  final String? branchName;
  final String branchCashCounterId;
  final String expenseHeadId;
  final String expenseHeadName;
  final double amount;
  final String? note;
  final DateTime createdAt;

  /// Head office ne pay kiya (HO cash counter se kata) — branch ko dikhane ke liye.
  final bool paidByHeadOffice;

  const ExpenseEntryModel({
    required this.id,
    required this.branchId,
    this.branchName,
    required this.branchCashCounterId,
    required this.expenseHeadId,
    required this.expenseHeadName,
    required this.amount,
    this.note,
    required this.createdAt,
    this.paidByHeadOffice = false,
  });

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  factory ExpenseEntryModel.fromJson(Map<String, dynamic> json) {
    final head = json['expense_heads'] as Map<String, dynamic>?;
    return ExpenseEntryModel(
      id: json['id']?.toString() ?? '',
      // Head office expense mein branch ki jagah head office ke columns.
      branchId: (json['branch_id'] ?? json['head_office_id'])?.toString() ?? '',
      branchCashCounterId:
          (json['branch_cash_counter_id'] ??
                  json['head_office_cash_counter_id'])
              ?.toString() ??
          '',
      branchName: (json['branches'] as Map<String, dynamic>?)?['branch_name']
          ?.toString(),
      expenseHeadId: json['expense_head_id']?.toString() ?? '',
      expenseHeadName: head?['name']?.toString() ?? '—',
      amount: _toDouble(json['amount']),
      note: json['note']?.toString(),
      paidByHeadOffice: json['paid_by_head_office'] == true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
