import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../data/datasource/user_remote_datasource.dart';
import '../../data/repository/user_repository.dart';
import 'user_state.dart';
import '../../../auth/data/model/user_model.dart';
import 'package:safishoe_app/core/utils/error_text.dart';

final userRemoteDatasourceProvider = Provider<UserRemoteDatasource>(
  (_) => UserRemoteDatasource(),
);

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(
    remoteDatasource: ref.read(userRemoteDatasourceProvider),
  );
});

class UserNotifier extends StateNotifier<UserState> {
  final UserRepository _repo;
  UserNotifier(this._repo) : super(const UserState());

  Future<void> loadAllUsers() async {
    state = state.copyWith(status: UserStatus.loading, errorMessage: null);
    try {
      final users = await _repo.getAllUsers();
      state = state.copyWith(status: UserStatus.success, users: users);
    } catch (e) {
      state = state.copyWith(
        status: UserStatus.error,
        errorMessage: friendlyError(e),
      );
    }
  }

  Future<void> loadUsersByBranch(String branchId) async {
    state = state.copyWith(status: UserStatus.loading, errorMessage: null);
    try {
      final users = await _repo.getUsersByBranch(branchId);
      state = state.copyWith(status: UserStatus.success, users: users);
    } catch (e) {
      state = state.copyWith(
        status: UserStatus.error,
        errorMessage: friendlyError(e),
      );
    }
  }

  /// Create user — branchIds auto assign (current user ki branches)
  Future<bool> createUser({
    required String email,
    required String password,
    required String username,
    required String role,
    String phoneNumber = '',
    List<String> branchIds = const [],
  }) async {
    // Screen ki list ko loading/error mein na badlo — dialog apna loading aur
    // error khud dikhata hai; list wahin rehti hai.
    try {
      final created = await _repo.createUser(
        email: email,
        password: password,
        username: username,
        role: role,
        phoneNumber: phoneNumber,
        branchIds: branchIds,
      );
      state = state.copyWith(
        status: UserStatus.success,
        users: [created, ...state.users],
        errorMessage: null,
      );
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: friendlyError(e));
      return false;
    }
  }

  /// Error text (null = ho gaya). Screen ki list ko loading/error mein nahi badalta.
  Future<String?> updateUserRole({
    required String userId,
    required String role,
  }) async {
    try {
      final updated = await _repo.updateUser(userId: userId, role: role);
      final list = state.users
          .map((u) => u.id == updated.id ? updated : u)
          .toList();
      state = state.copyWith(status: UserStatus.success, users: list);
      return null;
    } catch (e) {
      final msg = friendlyError(e);
      state = state.copyWith(errorMessage: msg);
      return msg;
    }
  }

  /// Error text (null = ho gaya). Screen ki list ko loading/error mein nahi badalta.
  Future<String?> toggleUserActive({
    required String userId,
    required bool isActive,
  }) async {
    try {
      final updated = await _repo.updateUser(
        userId: userId,
        isActive: isActive,
      );
      final list = state.users
          .map((u) => u.id == updated.id ? updated : u)
          .toList();
      state = state.copyWith(status: UserStatus.success, users: list);
      return null;
    } catch (e) {
      final msg = friendlyError(e);
      state = state.copyWith(errorMessage: msg);
      return msg;
    }
  }

  /// Username / email / phone edit. Error text (null = ho gaya).
  Future<String?> editUserDetails({
    required UserModel user,
    required String username,
    required String email,
    required String phoneNumber,
  }) async {
    try {
      final updated = await _repo.editUserDetails(
        user: user,
        username: username,
        email: email,
        phoneNumber: phoneNumber,
      );
      final list = state.users
          .map((u) => u.id == updated.id ? updated : u)
          .toList();
      state = state.copyWith(status: UserStatus.success, users: list);
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  /// Permanently deletes a user. Returns null on success, else the reason
  /// (e.g. the user has sales history and must be deactivated instead).
  Future<String?> deleteUser(String userId) async {
    try {
      await _repo.deleteUser(userId);
      state = state.copyWith(
        status: UserStatus.success,
        users: state.users.where((u) => u.id != userId).toList(),
      );
      return null;
    } catch (e) {
      // RPC ke apne saaf messages (RAISE EXCEPTION) seedha dikhao.
      return e is PostgrestException ? e.message : friendlyError(e);
    }
  }

  /// Returns null on success, else an error message.
  Future<String?> changeUserPassword({
    required String userId,
    required String newPassword,
  }) async {
    try {
      await _repo.changeUserPassword(userId: userId, newPassword: newPassword);
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<bool> assignBranchesToUser({
    required String userId,
    required List<String> branchIds,
  }) async {
    state = state.copyWith(); // purana error saaf
    try {
      await _repo.assignBranchesToUser(userId: userId, branchIds: branchIds);
      final updated = await _repo.getUserById(userId);
      final list = state.users
          .map((u) => u.id == updated.id ? updated : u)
          .toList();
      state = state.copyWith(users: list);
      return true;
    } catch (e) {
      // Screen ki list wahin rahe — error dialog ke snackbar mein dikhta hai.
      state = state.copyWith(errorMessage: friendlyError(e));
      return false;
    }
  }

  Future<bool> assignHeadOfficesToUser({
    required String userId,
    required List<String> headOfficeIds,
  }) async {
    state = state.copyWith(); // purana error saaf
    try {
      await _repo.assignHeadOfficesToUser(
        userId: userId,
        headOfficeIds: headOfficeIds,
      );
      final updated = await _repo.getUserById(userId);
      final list = state.users
          .map((u) => u.id == updated.id ? updated : u)
          .toList();
      state = state.copyWith(users: list);
      return true;
    } catch (e) {
      // Screen ki list wahin rahe — error dialog ke snackbar mein dikhta hai.
      state = state.copyWith(errorMessage: friendlyError(e));
      return false;
    }
  }
}

final userProvider = StateNotifierProvider<UserNotifier, UserState>((ref) {
  return UserNotifier(ref.read(userRepositoryProvider));
});
