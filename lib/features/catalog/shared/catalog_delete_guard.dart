import 'package:safishoe_app/core/db/soft_delete.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stock tables that point at catalog rows, and which FK columns each has.
const _stockTables = {
  'stock_inventory': {
    'product_id', 'size_id', 'color_id', 'brand_id', 'category_id', 'type_id',
    'company_id',
  },
  'branch_stock_inventory': {
    'product_id', 'size_id', 'color_id', 'brand_id', 'category_id', 'type_id',
  },
};

/// Deletes a catalog row only when no stock uses it.
///
/// The DB alone isn't enough: products CASCADE (deleting one soft-deletes its
/// head-office stock) and companies SET NULL does not apply to a soft delete.
/// So check every stock table first and refuse with a clear message.
/// [alsoCheck] adds non-stock tables to block on (e.g. purchase invoices for
/// a company, which would otherwise silently lose their company).
Future<void> deleteCatalogRow(
  SupabaseClient client, {
  required String table,
  required String column,
  required String id,
  required String label,
  Map<String, String> alsoCheck = const {},
}) async {
  for (final entry in _stockTables.entries) {
    if (!entry.value.contains(column)) continue;
    if (await _used(client, entry.key, column, id)) {
      throw Exception(
          'This $label is used in stock inventory and cannot be deleted');
    }
  }
  for (final entry in alsoCheck.entries) {
    if (await _used(client, entry.key, column, id)) {
      throw Exception(
          'This $label is used in ${entry.value} and cannot be deleted');
    }
  }
  try {
    await client.from(table).update(softDeleted()).eq('id', id);
  } on PostgrestException catch (e) {
    // Still referenced by invoices / returns / claims (FK RESTRICT).
    if (e.code == '23503') {
      throw Exception(
          'This $label is used in invoices or returns and cannot be deleted');
    }
    rethrow;
  }
}

Future<bool> _used(
    SupabaseClient client, String table, String column, String id) async {
  var query = client.from(table).select('id').eq(column, id);
  // Soft-deleted stock ab "use" nahi gina jata.
  if (table == 'stock_inventory') query = query.isFilter('deleted_at', null);
  final rows = await query.limit(1);
  return (rows as List).isNotEmpty;
}
