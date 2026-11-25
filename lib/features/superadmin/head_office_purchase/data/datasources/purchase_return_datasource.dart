import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/purchase_invoice_model.dart';
import '../models/purchase_return_model.dart';
import '../models/warehouse_stock_model.dart';

/// Head office purchase return datasource — warehouse ke baghair.
class PurchaseReturnDatasource {
  final SupabaseClient _client;

  PurchaseReturnDatasource(this._client);

  // ── Cash counter ─────────────────────────────────────────────────────────

  Future<WarehouseCashCounter> getOrCreateCounter() async {
    final res = await _client.rpc('get_or_create_ho_counter');
    return WarehouseCashCounter.fromJson(res as Map<String, dynamic>);
  }

  /// Aaj ki purchase return: [netAmount] hamesha total_return_purchase mein,
  /// lekin cash (net_amount) sirf [cashBack] jitna barhta hai (baqi hissa
  /// company ka udhaar kam karta hai).
  Future<void> recordReturnInCounter(
      {required double netAmount, required double cashBack}) async {
    final counter = await getOrCreateCounter();
    await _client.from('head_office_cash_counter').update({
      'net_amount': counter.netAmount + cashBack,
      'total_return_purchase': counter.totalReturnPurchase + netAmount,
    }).eq('id', counter.id);
  }

  // ── Generate return number ───────────────────────────────────────────────

  Future<String> generateReturnNumber() async {
    final res = await _client
        .from('purchase_returns')
        .select('return_number')
        .like('return_number', 'PR-%');

    int maxNumber = 0;
    for (final row in res as List) {
      final inv = row['return_number'] as String? ?? '';
      final dashIndex = inv.lastIndexOf('-');
      if (dashIndex != -1) {
        final n = int.tryParse(inv.substring(dashIndex + 1)) ?? 0;
        if (n > maxNumber) maxNumber = n;
      }
    }
    return 'PR-${(maxNumber + 1).toString().padLeft(6, '0')}';
  }

  // ── Fetch head office stock ──────────────────────────────────────────────

  Future<List<WarehouseStockModel>> fetchWarehouseStock({String search = ''}) async {
    var query = _client.from('v_head_office_stock').select();
    final q = search.trim().toLowerCase();
    if (q.isNotEmpty) query = query.ilike('search_text', '%$q%');
    final response = await query
        .order('product_name', ascending: true)
        .order('color_name', ascending: true)
        .limit(50);
    return (response as List)
        .map((e) => _fromViewRow(e as Map<String, dynamic>))
        .toList();
  }

  static WarehouseStockModel _fromViewRow(Map<String, dynamic> r) =>
      WarehouseStockModel.fromJson({
        ...r,
        'products': {
          'article_name': r['product_name'],
          'sale_price': r['sale_price'],
          'purchase_price': r['purchase_price'],
        },
        'sizes': {'number': r['size_name']},
        'colors': {'name': r['color_name']},
        'brands': {'name': r['brand_name']},
        'categories': {'name': r['category_name']},
        'types': {'name': r['type_name']},
        'companies': {'name': r['company_name']},
      });

  Future<WarehouseStockModel?> fetchStockByBarcode(String barcode) async {
    final res = await _client
        .from('v_head_office_stock')
        .select()
        .eq('barcode', barcode)
        .maybeSingle();
    if (res == null) return null;
    return _fromViewRow(res);
  }

  // ── Companies ────────────────────────────────────────────────────────────

  Future<List<StockLookupItem>> fetchCompanies() async {
    final res =
        await _client.from('companies').select('id, name').isFilter('deleted_at', null).order('name');
    return (res as List)
        .map((e) =>
            StockLookupItem(id: e['id'] as String, label: e['name'] as String))
        .toList();
  }

  Future<CompanyWithBalance?> fetchCompanyWithBalance(String companyId) async {
    final res = await _client
        .from('companies')
        .select('id, name, opening_balance')
        .isFilter('deleted_at', null)
        .eq('id', companyId)
        .maybeSingle();
    if (res == null) return null;
    return CompanyWithBalance.fromJson(res);
  }

  Future<void> updateCompanyOpeningBalance(
      String companyId, double newBalance) async {
    await _client
        .from('companies')
        .update({'opening_balance': newBalance}).eq('id', companyId);
  }

  // ── Invoice numbers (for linking a return to an invoice) ─────────────────

  Future<List<Map<String, String>>> fetchInvoiceNumbers(
      String headOfficeId) async {
    final res = await _client
        .from('purchase_invoices')
        .select('id, invoice_number')
        .eq('head_office_id', headOfficeId)
        .order('created_at', ascending: false);

    return (res as List)
        .map((e) => {
              'id': e['id'] as String,
              'label': e['invoice_number'] as String,
            })
        .toList();
  }

  // ── Decrement stock quantity (return → stock kamao) ──────────────────────

  Future<void> decrementStockQuantity(String stockId, int qty) async {
    final res = await _client
        .from('stock_inventory')
        .select('quantity')
        .isFilter('deleted_at', null)
        .eq('id', stockId)
        .single();
    final currentQty = (res['quantity'] as int? ?? 0);
    final newQty = (currentQty - qty).clamp(0, double.maxFinite.toInt());
    await _client
        .from('stock_inventory')
        .update({'quantity': newQty}).eq('id', stockId);
  }

  // ── Save purchase return + items ────────────────────────────────────────

  Future<PurchaseReturnModel> savePurchaseReturn({
    required String returnNumber,
    required String headOfficeId,
    String? companyId,
    String? originalInvoiceId,
    required double totalAmount,
    required double totalDiscount,
    required double netAmount,
    required List<ReturnCartItem> cartItems,
    String? notes,
  }) async {
    final returnRes = await _client
        .from('purchase_returns')
        .insert({
          'return_number': returnNumber,
          'original_invoice_id': originalInvoiceId,
          'company_id': companyId,
          'head_office_id': headOfficeId,
          'total_amount': totalAmount,
          'total_discount': totalDiscount,
          'net_amount': netAmount,
          'notes': notes,
        })
        .select('*, companies(name)')
        .single();

    final returnModel = PurchaseReturnModel.fromJson(returnRes);

    final itemsPayload = cartItems
        .map((item) => {
              'purchase_return_id': returnModel.id,
              'stock_id': item.stockId,
              'barcode': item.barcode,
              'product_id': item.productId,
              'size_id': item.sizeId,
              'color_id': item.colorId,
              'brand_id': item.brandId,
              'category_id': item.categoryId,
              'type_id': item.typeId,
              'quantity': item.quantity,
              'sale_price': item.salePrice,
              'purchase_price': item.purchasePrice,
              'discount_pct': item.discountPct,
              'discount_amount': item.purchaseDiscountAmount,
              'net_price': item.purchaseNetPrice,
              'line_total': item.purchaseLineTotal,
            })
        .toList();

    await _client.from('purchase_return_items').insert(itemsPayload);

    // STOCK DECREASE
    for (final item in cartItems) {
      await decrementStockQuantity(item.stockId, item.quantity);
    }

    // Raqam sirf ek dafa wapas aati hai: pehle company ka udhaar kam hota
    // hai (jitna baqi hai), aur sirf bacha hua hissa cash counter mein aata hai.
    var payableReduced = 0.0;
    if (companyId != null && netAmount > 0) {
      final current = await fetchCompanyWithBalance(companyId);
      final currentBal = current?.openingBalance ?? 0;
      payableReduced = netAmount < currentBal ? netAmount : currentBal;
      if (payableReduced > 0) {
        await updateCompanyOpeningBalance(companyId, currentBal - payableReduced);
      }
    }
    final cashBack = netAmount - payableReduced;
    if (netAmount > 0) {
      await recordReturnInCounter(netAmount: netAmount, cashBack: cashBack);
    }

    return returnModel;
  }

  // ── Fetch all returns ────────────────────────────────────────────────────

  Future<List<PurchaseReturnModel>> fetchReturns(String headOfficeId) async {
    final res = await _client
        .from('purchase_returns')
        .select('*, companies(name)')
        .eq('head_office_id', headOfficeId)
        .order('created_at', ascending: false);

    return (res as List)
        .map((e) => PurchaseReturnModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<PurchaseReturnModel> fetchReturnDetail(String returnId) async {
    final returnRes = await _client
        .from('purchase_returns')
        .select('*, companies(name)')
        .eq('id', returnId)
        .single();

    final itemsRes = await _client
        .from('purchase_return_items')
        .select('''
          *,
          products(article_name),
          sizes(number),
          colors(name),
          brands(name),
          categories(name),
          types(name)
        ''')
        .eq('purchase_return_id', returnId);

    final items = (itemsRes as List)
        .map((e) =>
            PurchaseReturnItemModel.fromJson(e as Map<String, dynamic>))
        .toList();

    return PurchaseReturnModel.fromJson(returnRes, items: items);
  }
}
