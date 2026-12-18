import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../head_office_purchase/data/models/warehouse_stock_model.dart';
import '../models/ho_assign_stock_model.dart';

/// Head office → branch stock assignment datasource.
/// Source stock: public.stock_inventory  (warehouse_id ke baghair)
/// Records: public.assign_stock_to_branch  (assigned_by = head office id)
class HoAssignStockDatasource {
  final SupabaseClient _client;

  HoAssignStockDatasource(this._client);

  // ── Generate assignment number ─────────────────────────────────────────────
  Future<String> generateAssignmentNumber() async {
    final res = await _client
        .from('assign_stock_to_branch')
        .select('assignment_number')
        .like('assignment_number', 'ASB-%');

    int maxNumber = 0;
    for (final row in res as List) {
      final num = row['assignment_number'] as String? ?? '';
      final dashIndex = num.lastIndexOf('-');
      if (dashIndex != -1) {
        final n = int.tryParse(num.substring(dashIndex + 1)) ?? 0;
        if (n > maxNumber) maxNumber = n;
      }
    }
    return 'ASB-${(maxNumber + 1).toString().padLeft(6, '0')}';
  }

  // ── Fetch all active branches ──────────────────────────────────────────────
  Future<List<HoBranchModel>> fetchBranches() async {
    final res = await _client
        .from('branches')
        .select('id, branch_name, city, phone_number, status')
        .isFilter('deleted_at', null)
        .eq('status', 'active')
        .order('branch_name');

    return (res as List)
        .map((e) => HoBranchModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ── Fetch head office stock ────────────────────────────────────────────────
  Future<List<WarehouseStockModel>> fetchHeadOfficeStock({String search = ''}) async {
    var query = _client.from('v_head_office_stock').select();
    final q = search.trim().toLowerCase();
    if (q.isNotEmpty) query = query.ilike('search_text', '%$q%');
    final res = await query
        .order('product_name', ascending: true)
        .order('color_name', ascending: true)
        .limit(50);
    return (res as List)
        .map((e) => _fromViewRow(e as Map<String, dynamic>))
        .toList();
  }

  Future<WarehouseStockModel?> fetchStockByBarcode(String barcode) async {
    final res = await _client
        .from('v_head_office_stock')
        .select()
        .eq('barcode', barcode)
        .maybeSingle();
    return res == null ? null : _fromViewRow(res);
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

  // ── Decrement head office stock quantity ──────────────────────────────────
  // Assignment save hone ke baad — pending status par bhi head office se ghata do
  Future<void> _decrementStockQuantity(String stockId, int qty) async {
    final res = await _client
        .from('stock_inventory')
        .select('quantity')
        .isFilter('deleted_at', null)
        .eq('id', stockId)
        .single();

    final currentQty = (res['quantity'] as num? ?? 0).toInt();
    final newQty = (currentQty - qty).clamp(0, currentQty);

    await _client
        .from('stock_inventory')
        .update({'quantity': newQty}).eq('id', stockId);
  }

  // ── Save assignment ────────────────────────────────────────────────────────
  Future<HoAssignStockModel> saveAssignment({
    required String assignmentNumber,
    required String headOfficeId,
    required String branchId,
    required List<HoAssignCartItem> cartItems,
    String? notes,
  }) async {
    final headerRes = await _client
        .from('assign_stock_to_branch')
        .insert({
          'assignment_number': assignmentNumber,
          'assigned_by': headOfficeId,
          'assigned_to': branchId,
          'status': 'pending',
          'notes': notes,
        })
        .select()
        .single();

    final assignmentId = headerRes['id'] as String;

    final itemRows = cartItems
        .map((item) => {
              'assignment_id': assignmentId,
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
              'discount': item.discount,
            })
        .toList();

    await _client.from('assign_stock_to_branch_items').insert(itemRows);

    // Head office stock ghata do — pending par bhi (warehouse flow ki tarah).
    for (final item in cartItems) {
      await _decrementStockQuantity(item.stockId, item.quantity);
    }

    return HoAssignStockModel.fromJson(headerRes);
  }

  // ── Fetch all assignments for this head office ────────────────────────────
  Future<List<HoAssignStockModel>> fetchAssignments(String headOfficeId) async {
    final res = await _client
        .from('assign_stock_to_branch')
        .select(
            '*, branches(branch_name), assign_stock_to_branch_items(quantity, purchase_price, sale_price)')
        .eq('assigned_by', headOfficeId)
        .order('created_at', ascending: false);

    final names = await _senderNames({headOfficeId});

    return (res as List)
        .map((e) => HoAssignStockModel.fromJson(e as Map<String, dynamic>,
            assignedByName: names[headOfficeId]))
        .toList();
  }

  // ── Branch → branch transfers (sab branches ke) ───────────────────────────
  // assigned_by kisi branch ki id ho to woh branch transfer hai.
  Future<List<HoAssignStockModel>> fetchBranchTransfers() async {
    final branchRes =
        await _client.from('branches').select('id, branch_name').isFilter('deleted_at', null);
    final branchNames = {
      for (final b in branchRes as List)
        b['id'] as String: b['branch_name'] as String? ?? '',
    };
    if (branchNames.isEmpty) return [];

    final res = await _client
        .from('assign_stock_to_branch')
        .select(
            '*, branches(branch_name), assign_stock_to_branch_items(quantity, purchase_price, sale_price)')
        .inFilter('assigned_by', branchNames.keys.toList())
        .order('created_at', ascending: false);

    return (res as List).map((e) {
      final json = e as Map<String, dynamic>;
      return HoAssignStockModel.fromJson(json,
          assignedByName: branchNames[json['assigned_by']]);
    }).toList();
  }

  // ── assigned_by → bhejne wale ka naam (head office ya branch) ─────────────
  // assigned_by par FK nahi, is liye embed ki jagah alag query.
  Future<Map<String, String>> _senderNames(Set<String> ids) async {
    final out = <String, String>{};
    final hoRes = await _client
        .from('head_offices')
        .select('id, head_office_name')
        .isFilter('deleted_at', null)
        .inFilter('id', ids.toList());
    for (final h in hoRes as List) {
      out[h['id'] as String] = h['head_office_name'] as String? ?? 'Head Office';
    }
    final missing = ids.where((id) => !out.containsKey(id)).toList();
    if (missing.isNotEmpty) {
      final bRes = await _client
          .from('branches')
          .select('id, branch_name')
          .isFilter('deleted_at', null)
          .inFilter('id', missing);
      for (final b in bRes as List) {
        out[b['id'] as String] = b['branch_name'] as String? ?? '';
      }
    }
    return out;
  }

  // ── Fetch assignment detail with items ────────────────────────────────────
  Future<HoAssignStockModel> fetchAssignmentDetail(String assignmentId) async {
    final headerRes = await _client
        .from('assign_stock_to_branch')
        .select('*, branches(branch_name)')
        .eq('id', assignmentId)
        .single();

    final itemsRes = await _client
        .from('assign_stock_to_branch_items')
        .select('''
          *,
          products   ( article_name ),
          sizes      ( number ),
          colors     ( name ),
          brands     ( name ),
          categories ( name ),
          types      ( name )
        ''')
        .eq('assignment_id', assignmentId);

    final items = (itemsRes as List)
        .map((e) => HoAssignStockItemModel.fromJson(e as Map<String, dynamic>))
        .toList();

    final assignedBy = headerRes['assigned_by'] as String;
    final names = await _senderNames({assignedBy});

    return HoAssignStockModel.fromJson(
      headerRes,
      items: items,
      assignedByName: names[assignedBy],
    );
  }

  // ── Accept assignment (RPC) ──────────────────────────────────────────────
  // branch_stock_inventory mein items daalta hai + status accepted.
  Future<void> acceptAssignment(String assignmentId) async {
    await _client.rpc(
      'accept_stock_assignment',
      params: {'p_assignment_id': assignmentId},
    );
  }

  // ── Reject assignment — head office stock wapas ───────────────────────────
  Future<void> rejectAssignment(String assignmentId) async {
    final itemsRes = await _client
        .from('assign_stock_to_branch_items')
        .select('stock_id, quantity')
        .eq('assignment_id', assignmentId);

    await _client
        .from('assign_stock_to_branch')
        .update({'status': 'rejected'}).eq('id', assignmentId);

    for (final row in itemsRes as List) {
      final stockId = row['stock_id'] as String;
      final qty = (row['quantity'] as num? ?? 0).toInt();

      final res = await _client
          .from('stock_inventory')
          .select('quantity')
          .isFilter('deleted_at', null)
          .eq('id', stockId)
          .single();

      final currentQty = (res['quantity'] as num? ?? 0).toInt();
      await _client
          .from('stock_inventory')
          .update({'quantity': currentQty + qty}).eq('id', stockId);
    }
  }
}
