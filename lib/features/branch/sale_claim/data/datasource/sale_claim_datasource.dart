import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../branch_counters/data/counter_filter.dart';
import '../../../branch_stock_inventory/data/model/branch_stock_model.dart';
import '../model/sale_claim_model.dart';

/// Sale claim — customer ki kharab nikli hui product ka Head Office ke naam
/// claim. Approve hone par branch stock se quantity minus hoti hai
/// (`approve_sale_claim` RPC, supabase_migration.sql).
class SaleClaimDatasource {
  final SupabaseClient _client;
  SaleClaimDatasource(this._client);

  static const _claimSelect = '''
    *,
    branches(branch_name),
    sale_invoices(invoice_number),
    customers(name),
    products(article_name),
    sizes(number),
    colors(name),
    brands(name),
    categories(name),
    types(name)
  ''';

  Future<String> generateClaimNumber() async {
    final res = await _client.rpc('generate_sale_claim_number');
    return res as String;
  }

  /// Branch stock se claim — invoice ki zaroorat nahi. [stock] wohi article
  /// jo customer ne liya aur ab wapas kar raha hai; [counterId] claim banane
  /// wale manager ka counter (counter-wise dikhane ke liye).
  Future<void> createClaim({
    required String branchId,
    required String headOfficeId,
    required BranchStockModel stock,
    required int quantity,
    required String reason,
    required String shoeCondition,
    required DateTime claimDate,
    String? counterId,
    String? claimedBy,
  }) async {
    final claimNumber = await generateClaimNumber();

    await _client.from('sale_claims').insert({
      'claim_number': claimNumber,
      'branch_id': branchId,
      'head_office_id': headOfficeId,
      'counter_id': counterId,
      'branch_stock_id': stock.id,
      'product_id': stock.productId,
      'size_id': stock.sizeId,
      'color_id': stock.colorId,
      'brand_id': stock.brandId,
      'category_id': stock.categoryId,
      'type_id': stock.typeId,
      'barcode': stock.barcode,
      'quantity': quantity,
      'sale_price': stock.salePrice,
      'purchase_price': stock.purchasePrice,
      'total_price': stock.salePrice * quantity,
      'reason': reason,
      'shoe_condition': shoeCondition,
      'claim_date': claimDate.toUtc().toIso8601String(),
      'claimed_by': claimedBy,
    });
  }

  /// [counterId] ho to sirf us counter ke claims (counter_id khali = branch
  /// ka default counter).
  Future<List<SaleClaimModel>> fetchBranchClaims(
    String branchId, {
    String? counterId,
  }) async {
    var query = _client
        .from('sale_claims')
        .select(_claimSelect)
        .eq('branch_id', branchId);
    if (counterId != null) {
      query = query.or(await counterOrFilter(_client, branchId, counterId));
    }
    return _parse(await query.order('created_at', ascending: false));
  }

  /// Head Office ko branches se aaye claims (approve/reject ke liye).
  Future<List<SaleClaimModel>> fetchIncomingClaims(String headOfficeId) async {
    final res = await _client
        .from('sale_claims')
        .select(_claimSelect)
        .eq('head_office_id', headOfficeId)
        .order('created_at', ascending: false);
    return _parse(res);
  }

  Future<void> approveClaim(
    String claimId, {
    String? reviewedBy,
    String? remarks,
  }) async {
    await _client.rpc(
      'approve_sale_claim',
      params: {
        'p_claim_id': claimId,
        'p_reviewed_by': reviewedBy,
        'p_remarks': remarks,
      },
    );
  }

  Future<void> rejectClaim(
    String claimId, {
    String? reviewedBy,
    String? remarks,
  }) async {
    await _client.rpc(
      'reject_sale_claim',
      params: {
        'p_claim_id': claimId,
        'p_reviewed_by': reviewedBy,
        'p_remarks': remarks,
      },
    );
  }

  List<SaleClaimModel> _parse(dynamic res) => (res as List)
      .map((e) => SaleClaimModel.fromJson(e as Map<String, dynamic>))
      .toList();
}
