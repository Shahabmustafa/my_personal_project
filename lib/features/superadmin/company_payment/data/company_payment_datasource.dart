import 'package:supabase_flutter/supabase_flutter.dart';

class CompanyPayment {
  final String id;
  final String companyName;
  final double amount;
  final double balanceBefore;
  final double balanceAfter;
  final String? note;
  final DateTime createdAt;

  const CompanyPayment({
    required this.id,
    required this.companyName,
    required this.amount,
    required this.balanceBefore,
    required this.balanceAfter,
    this.note,
    required this.createdAt,
  });

  static double _d(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  factory CompanyPayment.fromJson(Map<String, dynamic> j) => CompanyPayment(
        id: j['id'] as String,
        companyName: (j['companies'] as Map?)?['name']?.toString() ?? '',
        amount: _d(j['amount']),
        balanceBefore: _d(j['balance_before']),
        balanceAfter: _d(j['balance_after']),
        note: j['note'] as String?,
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
      );
}

class CompanyPaymentDatasource {
  final SupabaseClient _client;
  CompanyPaymentDatasource(this._client);

  /// Company ka baqaya (jo head office ko dena hai) = `opening_balance`.
  Future<double> fetchBalance(String companyId) async {
    final res = await _client
        .from('companies')
        .select('opening_balance')
        .isFilter('deleted_at', null)
        .eq('id', companyId)
        .single();
    return CompanyPayment._d(res['opening_balance']);
  }

  /// Aaj ka head office cash in hand.
  Future<double> fetchCashInHand() async {
    final res = await _client.rpc('get_or_create_ho_counter');
    final row = res is List ? res.first : res;
    return CompanyPayment._d((row as Map)['net_amount']);
  }

  Future<List<CompanyPayment>> fetchPayments({String? companyId}) async {
    var q = _client
        .from('company_payments')
        .select('*, companies(name)');
    if (companyId != null) q = q.eq('company_id', companyId);
    final res = await q.order('created_at', ascending: false).limit(200);
    return (res as List)
        .map((e) => CompanyPayment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> pay({
    required String companyId,
    required String headOfficeId,
    required double amount,
    String? note,
  }) async {
    await _client.rpc('pay_company', params: {
      'p_company_id': companyId,
      'p_head_office_id': headOfficeId,
      'p_amount': amount,
      'p_note': (note == null || note.trim().isEmpty) ? null : note.trim(),
    });
  }
}
