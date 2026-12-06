import '../datasource/expense_datasource.dart';
import '../model/expense_entry_model.dart';
import '../model/expense_head_model.dart';

class ExpenseRepository {
  final ExpenseDatasource _datasource;
  ExpenseRepository(this._datasource);

  Future<List<ExpenseHeadModel>> getHeads() => _datasource.getHeads();

  Future<ExpenseHeadModel> addHead({
    required String name,
    String? description,
  }) =>
      _datasource.addHead(name: name, description: description);

  Future<List<ExpenseEntryModel>> getEntriesByBranch(String branchId) =>
      _datasource.getEntriesByBranch(branchId);

  Future<List<ExpenseEntryModel>> getAllBranchEntries() =>
      _datasource.getAllBranchEntries();

  Future<String?> getTodaysCashCounterId(String branchId,
          {String? counterId}) =>
      _datasource.getTodaysCashCounterId(branchId, counterId: counterId);

  Future<void> addEntry({
    required String branchId,
    required String branchCashCounterId,
    required String expenseHeadId,
    required double amount,
    String? note,
    bool paidByHeadOffice = false,
  }) =>
      _datasource.addEntry(
        branchId: branchId,
        branchCashCounterId: branchCashCounterId,
        expenseHeadId: expenseHeadId,
        amount: amount,
        note: note,
        paidByHeadOffice: paidByHeadOffice,
      );

  Future<void> updateEntry({
    required String id,
    required String expenseHeadId,
    required double amount,
    String? note,
  }) =>
      _datasource.updateEntry(
        id: id,
        expenseHeadId: expenseHeadId,
        amount: amount,
        note: note,
      );

  Future<void> deleteEntry(String id) => _datasource.deleteEntry(id);

  Future<List<ExpenseEntryModel>> getEntriesByHeadOffice(String headOfficeId) =>
      _datasource.getEntriesByHeadOffice(headOfficeId);

  Future<void> addHeadOfficeEntry({
    required String headOfficeId,
    required String expenseHeadId,
    required double amount,
    String? note,
  }) =>
      _datasource.addHeadOfficeEntry(
        headOfficeId: headOfficeId,
        expenseHeadId: expenseHeadId,
        amount: amount,
        note: note,
      );

  Future<void> updateHeadOfficeEntry({
    required ExpenseEntryModel entry,
    required String expenseHeadId,
    required double amount,
    String? note,
  }) =>
      _datasource.updateHeadOfficeEntry(
        entry: entry,
        expenseHeadId: expenseHeadId,
        amount: amount,
        note: note,
      );

  Future<void> deleteHeadOfficeEntry(ExpenseEntryModel entry) =>
      _datasource.deleteHeadOfficeEntry(entry);
}
