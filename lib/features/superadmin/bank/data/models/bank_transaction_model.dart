/// Ek bank account par hui ek transaction (sale / return / exchange).
class BankTransactionModel {
  final String type; // Sale | Return | Exchange
  final String reference;
  final DateTime date;
  final bool isCredit; // true = paisa account mein aya
  final double amount;

  const BankTransactionModel({
    required this.type,
    required this.reference,
    required this.date,
    required this.isCredit,
    required this.amount,
  });
}
