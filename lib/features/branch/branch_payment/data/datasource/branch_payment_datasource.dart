import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../branch_counters/data/counter_filter.dart';
import '../model/branch_payment_model.dart';

class BranchPaymentDatasource {
  final SupabaseClient _client = Supabase.instance.client;

  /// Branch pays the Head Office — deducts from today's branch cash counter
  /// and leaves the payment `pending` until Admin accepts it.
  Future<void> createPayment({
    required String branchId,
    required double amount,
    String? notes,
    String? counterId,
  }) async {
    await _client.rpc(
      'create_branch_payment',
      params: {
        'p_branch_id': branchId,
        'p_amount': amount,
        'p_notes': notes,
        'p_counter_id': counterId,
      },
    );
  }

  Future<List<BranchPaymentModel>> fetchIncomingPayments(
    String headOfficeId,
  ) async {
    final res = await _client
        .from('branch_payments')
        .select('*, branches(branch_name)')
        .eq('head_office_id', headOfficeId)
        .order('paid_at', ascending: false);

    return (res as List)
        .map((e) => BranchPaymentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// [counterId] — manager ka apna counter (null counter_id = default counter).
  Future<List<BranchPaymentModel>> fetchBranchPayments(
    String branchId, {
    String? counterId,
  }) async {
    var query = _client
        .from('branch_payments')
        .select('*, branches(branch_name)')
        .eq('branch_id', branchId);
    if (counterId != null) {
      query = query.or(await counterOrFilter(_client, branchId, counterId));
    }
    final res = await query.order('paid_at', ascending: false);

    return (res as List)
        .map((e) => BranchPaymentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> acceptPayment(String paymentId) async {
    await _client.rpc(
      'accept_branch_payment',
      params: {'p_payment_id': paymentId},
    );
  }

  Future<void> rejectPayment(String paymentId) async {
    await _client.rpc(
      'reject_branch_payment',
      params: {'p_payment_id': paymentId},
    );
  }
}
