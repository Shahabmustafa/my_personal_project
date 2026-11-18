import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasource/branch_remote_datasource.dart';
import '../../data/model/branch_model.dart';
import '../../data/repository/branch_repository.dart';
import 'branch_state.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:safishoe_app/core/utils/error_text.dart';


final branchRemoteDatasourceProvider =
    Provider<BranchRemoteDatasource>((_) => BranchRemoteDatasource());

final branchRepositoryProvider = Provider<BranchRepository>((ref) {
  return BranchRepository(remoteDatasource: ref.read(branchRemoteDatasourceProvider));
});

class BranchNotifier extends StateNotifier<BranchState> {
  final BranchRepository _repo;
  BranchNotifier(this._repo) : super(const BranchState());

  Future<void> loadAllBranches() async {
    state = state.copyWith(status: BranchStatus.loading, errorMessage: null);
    try {
      final branches = await _repo.getAllBranches();
      state = state.copyWith(status: BranchStatus.success, branches: branches);
    } catch (e) {
      state = state.copyWith(status: BranchStatus.error, errorMessage: friendlyError(e));
    }
  }

  Future<void> loadUserBranches(List<String> branchIds) async {
    state = state.copyWith(status: BranchStatus.loading, errorMessage: null);
    try {
      final branches = await _repo.getBranchesForUser(branchIds);
      state = state.copyWith(status: BranchStatus.success, branches: branches);
    } catch (e) {
      state = state.copyWith(status: BranchStatus.error, errorMessage: friendlyError(e));
    }
  }

  static String _norm(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Same naam (case / extra spaces ignore) ki doosri branch pehle se hai?
  bool _nameTaken(BranchModel branch) => state.branches.any(
      (b) => b.id != branch.id && _norm(b.branchName) == _norm(branch.branchName));

  void _duplicateError(BranchModel branch) {
    state = state.copyWith(
        status: BranchStatus.error,
        errorMessage: 'A branch named "${branch.branchName.trim()}" already exists');
  }

  Future<void> createBranch(BranchModel branch) async {
    if (_nameTaken(branch)) return _duplicateError(branch);
    state = state.copyWith(status: BranchStatus.loading, errorMessage: null);
    try {
      final created = await _repo.createBranch(branch);
      state = state.copyWith(status: BranchStatus.success, branches: [...state.branches, created]);
    } catch (e) {
      state = state.copyWith(status: BranchStatus.error, errorMessage: friendlyError(e));
    }
  }

  Future<void> updateBranch(BranchModel branch) async {
    if (_nameTaken(branch)) return _duplicateError(branch);
    state = state.copyWith(status: BranchStatus.loading, errorMessage: null);
    try {
      final updated = await _repo.updateBranch(branch);
      final list = state.branches.map((b) => b.id == updated.id ? updated : b).toList();
      state = state.copyWith(status: BranchStatus.success, branches: list);
    } catch (e) {
      state = state.copyWith(status: BranchStatus.error, errorMessage: friendlyError(e));
    }
  }

  Future<void> deleteBranch(String id) async {
    state = state.copyWith(status: BranchStatus.loading, errorMessage: null);
    try {
      await _repo.deleteBranch(id);
      state = state.copyWith(status: BranchStatus.success, branches: state.branches.where((b) => b.id != id).toList());
    } catch (e) {
      state = state.copyWith(status: BranchStatus.error, errorMessage: friendlyError(e));
    }
  }
}

final branchProvider = StateNotifierProvider<BranchNotifier, BranchState>((ref) {
  return BranchNotifier(ref.read(branchRepositoryProvider));
});
