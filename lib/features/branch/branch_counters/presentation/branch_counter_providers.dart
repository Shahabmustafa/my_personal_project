import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../shared/current_branch_provider.dart';
import '../data/branch_counter_datasource.dart';
import '../data/branch_counter_model.dart';

final branchCounterDatasourceProvider = Provider<BranchCounterDatasource>(
  (_) => BranchCounterDatasource(),
);

/// Kisi bhi branch ke counters (superadmin screens ke liye bhi).
final branchCountersProvider =
    FutureProvider.family<List<BranchCounter>, String>((ref, branchId) {
      return ref.read(branchCounterDatasourceProvider).fetchByBranch(branchId);
    });

final branchManagersProvider =
    FutureProvider.family<List<CounterManagerOption>, String>((ref, branchId) {
      return ref
          .read(branchCounterDatasourceProvider)
          .fetchBranchManagers(branchId);
    });

/// Logged-in branch ke counters.
final currentBranchCountersProvider = Provider<List<BranchCounter>>((ref) {
  final id = ref.watch(currentBranchIdProvider);
  return ref.watch(branchCountersProvider(id)).value ?? const [];
});

/// Agar logged-in user manager hai aur kisi counter par assign hai to wahi
/// counter (uska hisaab sirf usi counter ka). Warna null.
final myCounterIdProvider = Provider<String?>((ref) {
  final user = ref.watch(authProvider).user;
  if (user == null || !user.isManager) return null;
  for (final c in ref.watch(currentBranchCountersProvider)) {
    if (c.managerId == user.id) return c.id;
  }
  return null;
});

/// Cash Counter screen par chuna hua counter (null = sab counters).
/// Manager ke liye hamesha uska apna counter lagta hai.
final selectedCounterIdProvider = StateProvider<String?>((_) => null);

/// Jis counter ka hisaab ab dikhana/likhna hai: manager ka apna, warna
/// chuna hua, warna (sirf ek counter ho to) wahi.
final effectiveCounterIdProvider = Provider<String?>((ref) {
  final mine = ref.watch(myCounterIdProvider);
  if (mine != null) return mine;
  final counters = ref.watch(currentBranchCountersProvider);
  final sel = ref.watch(selectedCounterIdProvider);
  if (sel != null && counters.any((c) => c.id == sel)) return sel;
  if (counters.length == 1) return counters.first.id;
  return null;
});
