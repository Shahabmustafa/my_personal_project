import 'package:safishoe_app/core/db/soft_delete.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/expense_entry_model.dart';
import '../model/expense_head_model.dart';

class ExpenseDatasource {
  final SupabaseClient _client;
  ExpenseDatasource(this._client);

  Future<List<ExpenseHeadModel>> getHeads() async {
    final data = await _client
        .from('expense_heads')
        .select()
        .eq('is_active', true)
        .order('name', ascending: true);
    return (data as List)
        .map((e) => ExpenseHeadModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ExpenseHeadModel> addHead({
    required String name,
    String? description,
  }) async {
    final data = await _client
        .from('expense_heads')
        .insert({'name': name, 'description': description})
        .select()
        .single();
    return ExpenseHeadModel.fromJson(data);
  }

  /// [counterId] — manager ka apna counter: sirf us counter ki cash row se
  /// juri expense. null = poori branch.
  Future<List<ExpenseEntryModel>> getEntriesByBranch(
    String branchId, {
    String? counterId,
  }) async {
    if (branchId.isEmpty) return [];
    var query = _client
        .from('expense_entries')
        .select(
          counterId == null
              ? '*, expense_heads(name)'
              : '*, expense_heads(name), branch_cash_counter!inner(counter_id)',
        )
        .isFilter('deleted_at', null)
        .eq('branch_id', branchId);
    if (counterId != null) {
      query = query.eq('branch_cash_counter.counter_id', counterId);
    }
    final data = await query.order('created_at', ascending: false);
    return (data as List)
        .map((e) => ExpenseEntryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Saari branches ka expense (superadmin "All Branches" view).
  Future<List<ExpenseEntryModel>> getAllBranchEntries() async {
    final data = await _client
        .from('expense_entries')
        .select('*, expense_heads(name), branches(branch_name)')
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);
    return (data as List)
        .map((e) => ExpenseEntryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Aaj ke din ka branch_cash_counter row (nightly cron se banta hai) —
  /// expense entry usi se link hoti hai.
  /// [counterId] null ho to branch ka default (pehla) counter.
  Future<String?> getTodaysCashCounterId(
    String branchId, {
    String? counterId,
  }) async {
    if (branchId.isEmpty) return null;
    var c = counterId;
    c ??= (await _client.rpc(
      'default_counter_id',
      params: {'p_branch': branchId},
    ))?.toString();
    if (c == null) return null;
    final id = await _client.rpc(
      'get_or_create_counter_row',
      params: {'p_counter': c},
    );
    return id?.toString();
  }

  Future<void> addEntry({
    required String branchId,
    required String branchCashCounterId,
    required String expenseHeadId,
    required double amount,
    String? note,
    bool paidByHeadOffice = false,
  }) async {
    await _client.from('expense_entries').insert({
      'branch_id': branchId,
      'branch_cash_counter_id': branchCashCounterId,
      'expense_head_id': expenseHeadId,
      'amount': amount,
      'note': note,
      if (paidByHeadOffice) 'paid_by_head_office': true,
    });
  }

  Future<void> updateEntry({
    required String id,
    required String expenseHeadId,
    required double amount,
    String? note,
  }) async {
    await _client
        .from('expense_entries')
        .update({
          'expense_head_id': expenseHeadId,
          'amount': amount,
          'note': note,
        })
        .eq('id', id);
  }

  Future<void> deleteEntry(String id) async {
    await _client.from('expense_entries').update(softDeleted()).eq('id', id);
  }

  // ── Head office (superadmin) ki apni expense — `head_office_expenses` ────
  // Purchase wale kharche bhi isi table mein hain. Is table pe koi trigger
  // nahi, is liye cash counter yahin se update hota hai (purchase jaisa).

  Future<List<ExpenseEntryModel>> getEntriesByHeadOffice(
    String headOfficeId,
  ) async {
    if (headOfficeId.isEmpty) return [];
    final data = await _client
        .from('head_office_expenses')
        .select('*, expense_heads(name)')
        .isFilter('deleted_at', null)
        .eq('head_office_id', headOfficeId)
        .order('created_at', ascending: false);
    return (data as List)
        .map((e) => ExpenseEntryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // Add / edit / delete database ke atomic functions se hote hain — wahi
  // Cash in Hand check karte hain aur cash counter update karte hain.

  Future<void> addHeadOfficeEntry({
    required String headOfficeId,
    required String expenseHeadId,
    required double amount,
    String? note,
  }) async {
    await _client.rpc(
      'add_head_office_expense',
      params: {
        'p_head_office_id': headOfficeId,
        'p_expense_head_id': expenseHeadId,
        'p_amount': amount,
        'p_note': note,
      },
    );
  }

  Future<void> updateHeadOfficeEntry({
    required ExpenseEntryModel entry,
    required String expenseHeadId,
    required double amount,
    String? note,
  }) async {
    await _client.rpc(
      'update_head_office_expense',
      params: {
        'p_id': entry.id,
        'p_expense_head_id': expenseHeadId,
        'p_amount': amount,
        'p_note': note,
      },
    );
  }

  Future<void> deleteHeadOfficeEntry(ExpenseEntryModel entry) async {
    await _client.rpc('delete_head_office_expense', params: {'p_id': entry.id});
  }
}
