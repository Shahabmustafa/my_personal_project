import 'package:safishoe_app/core/db/soft_delete.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/bank_head_model.dart';
import '../models/bank_entry_model.dart';
import '../models/bank_transaction_model.dart';

class BankDatasource {
  final SupabaseClient _client;
  BankDatasource(this._client);

  // ─── BANK HEADS ──────────────────────────────────────────────────────────────

  Future<List<BankHeadModel>> fetchBankHeads() async {
    final response = await _client
        .from('bank_heads')
        .select('*')
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);

    return (response as List)
        .map((e) => BankHeadModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> insertBankHead(String bankName) async {
    await _client.from('bank_heads').insert({'bank_name': bankName});
  }

  Future<void> deleteBankHead(String id) async {
    await _client.from('bank_heads').update(softDeleted()).eq('id', id);
  }

  // ─── BANK ENTRIES ────────────────────────────────────────────────────────────

  Future<List<BankEntryModel>> fetchBankEntries() async {
    final response = await _client
        .from('bank_entries')
        .select('*, bank_heads(bank_name), branches(branch_name, address, city)')
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);

    return (response as List)
        .map((e) => BankEntryModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> insertBankEntry({
    required String bankId,
    required String branchId,
    required String accountNumber,
    required double openingBalance,
  }) async {
    await _client.from('bank_entries').insert({
      'bank_id':         bankId,
      'branch_id':       branchId,
      'account_number':  accountNumber,
      'opening_balance': openingBalance,
    });
  }

  Future<void> deleteBankEntry(String id) async {
    await _client.from('bank_entries').update(softDeleted()).eq('id', id);
  }

  // ─── BANK TRANSACTIONS ───────────────────────────────────────────────────────

  /// Is account par aye hue saare card payments: sale (credit), return
  /// (refund = debit), exchange (collect = credit, refund = debit).
  Future<List<BankTransactionModel>> fetchBankTransactions(
      String bankEntryId) async {
    final results = await Future.wait([
      _client
          .from('sale_invoice_payments')
          .select('amount, created_at, sale_invoices(invoice_number)')
          .eq('bank_entry_id', bankEntryId)
          .eq('payment_type', 'card'),
      _client
          .from('sale_return_payments')
          .select('amount, created_at, sale_returns(return_number)')
          .eq('bank_entry_id', bankEntryId)
          .eq('payment_type', 'card'),
      _client
          .from('sale_exchange_payments')
          .select('amount, direction, created_at, sale_exchanges(exchange_number)')
          .eq('bank_entry_id', bankEntryId)
          .eq('payment_type', 'card'),
    ]);

    final out = <BankTransactionModel>[];
    double num_(dynamic v) => (v as num?)?.toDouble() ?? 0;
    String ref(dynamic parent, String key) =>
        (parent is Map ? parent[key]?.toString() : null) ?? '—';

    for (final r in results[0] as List) {
      out.add(BankTransactionModel(
        type: 'Sale',
        reference: ref(r['sale_invoices'], 'invoice_number'),
        date: DateTime.parse(r['created_at'] as String),
        isCredit: true,
        amount: num_(r['amount']),
      ));
    }
    for (final r in results[1] as List) {
      out.add(BankTransactionModel(
        type: 'Return',
        reference: ref(r['sale_returns'], 'return_number'),
        date: DateTime.parse(r['created_at'] as String),
        isCredit: false,
        amount: num_(r['amount']),
      ));
    }
    for (final r in results[2] as List) {
      out.add(BankTransactionModel(
        type: 'Exchange',
        reference: ref(r['sale_exchanges'], 'exchange_number'),
        date: DateTime.parse(r['created_at'] as String),
        isCredit: r['direction'] == 'collect',
        amount: num_(r['amount']),
      ));
    }
    out.sort((a, b) => b.date.compareTo(a.date));
    return out;
  }
}
