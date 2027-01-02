import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../branch_counters/presentation/branch_counter_providers.dart'
    show myCounterIdProvider;
import '../../../shared/current_branch_provider.dart';
import '../../data/datasource/expense_datasource.dart';
import '../../data/model/expense_entry_model.dart';
import '../../data/model/expense_head_model.dart';
import '../../data/repository/expense_repository.dart';
import 'package:safishoe_app/core/utils/error_text.dart';

// ── Infrastructure ────────────────────────────────────────────────────────

final expenseDatasourceProvider = Provider<ExpenseDatasource>(
  (ref) => ExpenseDatasource(Supabase.instance.client),
);

final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => ExpenseRepository(ref.read(expenseDatasourceProvider)),
);

// ── State ──────────────────────────────────────────────────────────────────

class ExpenseState {
  final List<ExpenseEntryModel> entries;
  final List<ExpenseHeadModel> heads;
  final bool isLoading;
  final bool isSaving;
  final String? error;

  const ExpenseState({
    this.entries = const [],
    this.heads = const [],
    this.isLoading = false,
    this.isSaving = false,
    this.error,
  });

  double get totalExpense => entries.fold(0, (s, e) => s + e.amount);

  ExpenseState copyWith({
    List<ExpenseEntryModel>? entries,
    List<ExpenseHeadModel>? heads,
    bool? isLoading,
    bool? isSaving,
    String? error,
    bool clearError = false,
  }) => ExpenseState(
    entries: entries ?? this.entries,
    heads: heads ?? this.heads,
    isLoading: isLoading ?? this.isLoading,
    isSaving: isSaving ?? this.isSaving,
    error: clearError ? null : error ?? this.error,
  );
}

/// Kis ka expense — ek branch ka (`expense_entries`) ya head office ka apna
/// (`head_office_expenses`). Superadmin dono choose kar sakta hai.
class ExpenseScope {
  final String id;
  final bool isHeadOffice;

  /// Superadmin ka "All Branches" view — saari branches ki entries.
  final bool isAllBranches;
  const ExpenseScope.branch(this.id)
    : isHeadOffice = false,
      isAllBranches = false;
  const ExpenseScope.headOffice(this.id)
    : isHeadOffice = true,
      isAllBranches = false;
  const ExpenseScope.allBranches()
    : id = '',
      isHeadOffice = false,
      isAllBranches = true;

  @override
  bool operator ==(Object other) =>
      other is ExpenseScope &&
      other.id == id &&
      other.isHeadOffice == isHeadOffice &&
      other.isAllBranches == isAllBranches;

  @override
  int get hashCode => Object.hash(id, isHeadOffice, isAllBranches);
}

class ExpenseNotifier extends StateNotifier<ExpenseState> {
  final ExpenseRepository _repo;
  final ExpenseScope _scope;

  /// Manager ka apna counter — branch scope par sirf us counter ka kharcha.
  final String? _counterId;

  ExpenseNotifier(this._repo, this._scope, [this._counterId])
    : super(const ExpenseState()) {
    if (_scope.id.isNotEmpty || _scope.isAllBranches) load();
  }

  String get _branchId => _scope.id;

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final results = await Future.wait([
        _scope.isAllBranches
            ? _repo.getAllBranchEntries()
            : _scope.isHeadOffice
            ? _repo.getEntriesByHeadOffice(_scope.id)
            : _repo.getEntriesByBranch(_branchId, counterId: _counterId),
        _repo.getHeads(),
      ]);
      state = state.copyWith(
        isLoading: false,
        entries: results[0] as List<ExpenseEntryModel>,
        heads: results[1] as List<ExpenseHeadModel>,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: friendlyError(e));
    }
  }

  Future<String?> addExpense({
    required String expenseHeadId,
    required double amount,
    String? note,
    bool paidByHeadOffice = false,
    String? counterId,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      if (_scope.isHeadOffice) {
        await _repo.addHeadOfficeEntry(
          headOfficeId: _scope.id,
          expenseHeadId: expenseHeadId,
          amount: amount,
          note: note,
        );
        await load();
        state = state.copyWith(isSaving: false);
        return null;
      }
      final cashRowId = await _repo.getTodaysCashCounterId(
        _branchId,
        counterId: counterId,
      );
      if (cashRowId == null) {
        state = state.copyWith(isSaving: false);
        return "Today's cash counter not found for this branch yet.";
      }
      await _repo.addEntry(
        branchId: _branchId,
        branchCashCounterId: cashRowId,
        expenseHeadId: expenseHeadId,
        amount: amount,
        note: note,
        paidByHeadOffice: paidByHeadOffice,
      );
      await load();
      state = state.copyWith(isSaving: false);
      return null;
    } catch (e) {
      // Error sirf return hota hai (dialog snackbar dikhata hai) — state.error
      // set karne se poori list "Something went wrong" ban jati thi.
      state = state.copyWith(isSaving: false);
      return friendlyError(e);
    }
  }

  /// Salary advance — expense ban jata hai aur employee ki agli salary se
  /// minus hota hai. Head office admin ho to HO cash se, manager ho to branch
  /// counter se (DB function role dekh kar khud tay karta hai).
  Future<String?> giveSalaryAdvance({
    required String employeeSalaryId,
    required double amount,
    String? note,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await Supabase.instance.client.rpc(
        'give_salary_advance',
        params: {
          'p_employee_salary_id': employeeSalaryId,
          'p_amount': amount,
          'p_note': note,
        },
      );
      await load();
      state = state.copyWith(isSaving: false);
      return null;
    } catch (e) {
      state = state.copyWith(isSaving: false);
      return friendlyError(e);
    }
  }

  Future<String?> updateExpense({
    required ExpenseEntryModel entry,
    required String expenseHeadId,
    required double amount,
    String? note,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      if (_scope.isHeadOffice) {
        await _repo.updateHeadOfficeEntry(
          entry: entry,
          expenseHeadId: expenseHeadId,
          amount: amount,
          note: note,
        );
      } else {
        await _repo.updateEntry(
          id: entry.id,
          expenseHeadId: expenseHeadId,
          amount: amount,
          note: note,
        );
      }
      await load();
      state = state.copyWith(isSaving: false);
      return null;
    } catch (e) {
      // Error sirf return hota hai (dialog snackbar dikhata hai) — state.error
      // set karne se poori list "Something went wrong" ban jati thi.
      state = state.copyWith(isSaving: false);
      return friendlyError(e);
    }
  }

  Future<String?> addHead({required String name, String? description}) async {
    try {
      final head = await _repo.addHead(name: name, description: description);
      state = state.copyWith(heads: [...state.heads, head]);
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<String?> deleteExpense(ExpenseEntryModel entry) async {
    try {
      if (_scope.isHeadOffice) {
        await _repo.deleteHeadOfficeEntry(entry);
      } else {
        await _repo.deleteEntry(entry.id);
      }
      await load();
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }
}

final expenseProvider =
    StateNotifierProvider.family<ExpenseNotifier, ExpenseState, ExpenseScope>(
      (ref, scope) => ExpenseNotifier(
        ref.read(expenseRepositoryProvider),
        scope,
        scope.isHeadOffice || scope.isAllBranches
            ? null
            : ref.watch(myCounterIdProvider),
      ),
    );

/// Branch user ka apna scope (logged-in branch).
final currentBranchExpenseScopeProvider = Provider<ExpenseScope>(
  (ref) => ExpenseScope.branch(ref.watch(currentBranchIdProvider)),
);

/// Salary advance dete waqt chunne wala employee.
class AdvanceEmployee {
  final String id; // employee_salary id
  final String name;
  final String role;
  const AdvanceEmployee(this.id, this.name, this.role);
}

/// Is branch ke employees (advance ke liye).
final advanceEmployeesProvider = FutureProvider.autoDispose
    .family<List<AdvanceEmployee>, String>((ref, branchId) async {
      if (branchId.isEmpty) return const [];
      final res = await Supabase.instance.client
          .from('employee_salary')
          .select('id, users(username, role)')
          .eq('branch_id', branchId)
          .isFilter('deleted_at', null);
      final list = [
        for (final r in res as List)
          AdvanceEmployee(
            (r as Map)['id'] as String,
            ((r['users'] as Map?)?['username'] as String?) ?? '—',
            ((r['users'] as Map?)?['role'] as String?) ?? '',
          ),
      ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
