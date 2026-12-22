import 'package:supabase_flutter/supabase_flutter.dart';

/// PostgREST `or(...)` filter: sirf [counterId] ka data. Jis document par
/// counter_id khali ho woh branch ke default (sabse purane) counter ka maana
/// jata hai, is liye default counter ke liye NULL rows bhi shamil hoti hain.
Future<String> counterOrFilter(
  SupabaseClient client,
  String branchId,
  String counterId,
) async {
  final def = (await client.rpc(
    'default_counter_id',
    params: {'p_branch': branchId},
  ))?.toString();
  return def == counterId
      ? 'counter_id.eq.$counterId,counter_id.is.null'
      : 'counter_id.eq.$counterId';
}
