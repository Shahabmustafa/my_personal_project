import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/head_office_cash_counter_model.dart';

class HeadOfficeCashCounterRemoteDatasource {
  final SupabaseClient _client = Supabase.instance.client;

  /// Fetch all records, ordered by date descending. Ensures today's row
  /// exists first (same RPC the purchase screens use to open the counter).
  Future<List<HeadOfficeCashCounterModel>> getAll() async {
    await _client.rpc('get_or_create_ho_counter');

    final data = await _client
        .from('head_office_cash_counter')
        .select()
        .order('counter_date', ascending: false);

    final paid = <String, double>{};

    // Karachi (UTC+5) ke hisab se din ka key.
    String dayKey(String ts) {
      final d = DateTime.parse(ts).toUtc().add(const Duration(hours: 5));
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }

    final payments = await _client
        .from('branch_payments')
        .select('amount, paid_at')
        .eq('status', 'accepted');
    for (final p in payments as List) {
      final k = dayKey(p['paid_at'].toString());
      paid[k] = (paid[k] ?? 0) + HeadOfficeCashCounterModel.toDouble(p['amount']);
    }

    return (data as List).map((e) {
      final m = HeadOfficeCashCounterModel.fromJson(e);
      final d = m.counterDate;
      final k =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      return m.withDayTotals(branchPayments: paid[k] ?? 0);
    }).toList();
  }

  /// Cash counter mein amount add ('in') ya nikalna ('out').
  Future<void> cashInOut(
      {required bool isIn, required double amount, String? note}) async {
    await _client.rpc('head_office_cash_in_out', params: {
      'p_type': isIn ? 'in' : 'out',
      'p_amount': amount,
      'p_note': note,
    });
  }
}
