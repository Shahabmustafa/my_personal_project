import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/db/soft_delete.dart';
import 'branch_counter_model.dart';

class BranchCounterDatasource {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<BranchCounter>> fetchByBranch(String branchId) async {
    if (branchId.isEmpty) return [];
    final res = await _client
        .from('branch_counters')
        .select('*, users(username)')
        .eq('branch_id', branchId)
        .isFilter('deleted_at', null)
        .order('created_at');
    return (res as List)
        .map((e) => BranchCounter.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Is branch ke managers (counter assign karne ke liye).
  Future<List<CounterManagerOption>> fetchBranchManagers(
    String branchId,
  ) async {
    final res = await _client
        .from('user_branches')
        .select('user_id, users(id, username, role)')
        .eq('branch_id', branchId);
    final out = <CounterManagerOption>[];
    for (final e in res as List) {
      final u = (e as Map<String, dynamic>)['users'] as Map<String, dynamic>?;
      if (u != null && u['role'] == 'manager') {
        out.add(
          CounterManagerOption(
            u['id'].toString(),
            u['username']?.toString() ?? '',
          ),
        );
      }
    }
    return out;
  }

  Future<void> create({
    required String branchId,
    required String name,
    String? managerId,
  }) async {
    await _client.from('branch_counters').insert({
      'branch_id': branchId,
      'name': name,
      'manager_id': managerId,
    });
  }

  Future<void> update({
    required String id,
    required String name,
    String? managerId,
  }) async {
    await _client
        .from('branch_counters')
        .update({'name': name, 'manager_id': managerId})
        .eq('id', id);
  }

  Future<void> delete(String id) async {
    await _client.from('branch_counters').update(softDeleted()).eq('id', id);
  }
}
