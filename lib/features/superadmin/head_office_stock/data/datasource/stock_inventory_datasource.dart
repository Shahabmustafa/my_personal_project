import 'package:safishoe_app/core/db/soft_delete.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../../core/pagination/pagination.dart';
import '../model/stock_inventory_model.dart';

class StockInventoryDatasource {
  final SupabaseClient _client;

  StockInventoryDatasource(this._client);

  static const _table = 'stock_inventory';

  static StockInventoryModel _fromViewRow(Map<String, dynamic> r) =>
      StockInventoryModel.fromJson({
        ...r,
        'products': {'article_name': r['product_name']},
        'sizes': {'number': r['size_name']},
        'colors': {'name': r['color_name']},
        'brands': {'name': r['brand_name']},
        'categories': {'name': r['category_name']},
        'types': {'name': r['type_name']},
        'companies': {'name': r['company_name']},
      });

  /// Server-paginated + searched page of head-office stock (via
  /// `v_head_office_stock`).
  Future<PageResult<StockInventoryModel>> fetchPage(PageRequest request) async {
    var query = _client.from('v_head_office_stock').select();
    if (request.search.isNotEmpty) {
      query = query.ilike('search_text', '%${request.search.toLowerCase()}%');
    }
    if (request.filters['low_stock'] == true) {
      query = query.lte('quantity', 5);
    }
    for (final key in const ['category_id', 'type_id', 'brand_id', 'size_id']) {
      final v = request.filters[key];
      if (v is String && v.isNotEmpty) query = query.eq(key, v);
    }
    switch (request.filters['stock_level']) {
      case 'low':
        query = query.gte('quantity', 1).lt('quantity', 5);
      case 'out':
        query = query.lte('quantity', 0);
    }
    final result = await runSupabasePage(
      query
          // Same article (product + color + brand + category + type) sits
          // together so its sizes group into one row.
          .order('product_name', ascending: true)
          .order('color_name', ascending: true)
          .order('brand_name', ascending: true)
          .order('category_name', ascending: true)
          .order('type_name', ascending: true)
          .order('id', ascending: true),
      request: request,
    );
    return result.map(_fromViewRow);
  }

  /// Every size of one article in head-office stock (for the sizes panel).
  Future<List<StockInventoryModel>> fetchVariants(StockInventoryModel s) async {
    final res = await _client
        .from('v_head_office_stock')
        .select()
        .eq('product_id', s.productId)
        .eq('color_id', s.colorId)
        .eq('brand_id', s.brandId)
        .eq('category_id', s.categoryId)
        .eq('type_id', s.typeId);
    return (res as List)
        .map((e) => _fromViewRow(e as Map<String, dynamic>))
        .toList();
  }

  static const _joins = '''
    *,
    products(article_name, sale_price, purchase_price),
    sizes(number),
    brands(name),
    companies(name),
    colors(name),
    categories(name),
    types(name)
  ''';

  Future<List<StockInventoryModel>> fetchAll() async {
    final response = await _client
        .from(_table)
        .select(_joins)
        .isFilter('deleted_at', null);
    final list = (response as List)
        .map((e) => StockInventoryModel.fromJson(e as Map<String, dynamic>))
        .toList();

    list.sort((a, b) {
      final nameCompare = (a.productName ?? '').toLowerCase().compareTo(
        (b.productName ?? '').toLowerCase(),
      );
      if (nameCompare != 0) return nameCompare;
      return b.quantity.compareTo(a.quantity);
    });

    return list;
  }

  Future<bool> barcodeExists(String barcode) async {
    final res = await _client
        .from(_table)
        .select('id')
        .isFilter('deleted_at', null)
        .eq('barcode', barcode)
        .maybeSingle();
    return res != null;
  }

  Future<bool> skuExists({
    required String productId,
    required String sizeId,
    required String brandId,
    String? companyId,
    required String colorId,
    required String categoryId,
    required String typeId,
  }) async {
    final res = await _client
        .from(_table)
        .select('id')
        .isFilter('deleted_at', null)
        .eq('product_id', productId)
        .eq('size_id', sizeId)
        .eq('brand_id', brandId)
        .eq('color_id', colorId)
        .eq('category_id', categoryId)
        .eq('type_id', typeId)
        .maybeSingle();
    return res != null;
  }

  Future<List<StockInventoryModel>> insertBatch(
    List<StockInventoryModel> stocks,
  ) async {
    final payload = stocks.map((s) => s.toInsertJson()).toList();
    final response = await _client.from(_table).insert(payload).select(_joins);
    return (response as List)
        .map((e) => StockInventoryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<StockInventoryModel> updateQuantity(
    String stockId,
    int quantity,
  ) async {
    final response = await _client
        .from(_table)
        .update({'quantity': quantity})
        .eq('id', stockId)
        .select(_joins)
        .single();
    return StockInventoryModel.fromJson(response);
  }

  /// Article ke har size/color par — head office aur saari branches mein.
  /// Lautata hai kitni branches ko notification gayi.
  Future<int> applyArticleDiscount(String productId, double discount) async {
    final res = await _client.rpc(
      'apply_article_discount',
      params: {'p_product_id': productId, 'p_discount': discount},
    );
    return (res as num).toInt();
  }

  /// Size/color/brand/category/type/company badalta hai — DB function usi
  /// stock ke branch stock, assignments aur returns mein bhi laga deta hai.
  Future<void> updateAttributes({
    required String stockId,
    required String sizeId,
    required String colorId,
    required String brandId,
    required String categoryId,
    required String typeId,
    String? companyId,
  }) async {
    await _client.rpc(
      'update_stock_attributes',
      params: {
        'p_stock_id': stockId,
        'p_size_id': sizeId,
        'p_color_id': colorId,
        'p_brand_id': brandId,
        'p_category_id': categoryId,
        'p_type_id': typeId,
        'p_company_id': companyId,
      },
    );
  }

  Future<void> deleteStock(String stockId) async {
    await _client.from(_table).update(softDeleted()).eq('id', stockId);
  }
}
