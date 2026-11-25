import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Lightweight lookup model used in dropdowns.
class StockLookupItem {
  final String id;
  final String label;

  const StockLookupItem({required this.id, required this.label});
}

/// Reads the small catalog tables (products, sizes, ...) used by the
/// head-office stock dialog dropdowns.
class StockLookupDatasource {
  final SupabaseClient _client;

  StockLookupDatasource(this._client);

  Future<List<StockLookupItem>> fetchProducts() async {
    final res = await _client
        .from('products')
        .select('id, article_name')
        .isFilter('deleted_at', null)
        .order('article_name');
    return (res as List)
        .map((e) => StockLookupItem(
        id: e['id'] as String, label: e['article_name'] as String))
        .toList();
  }

  Future<List<StockLookupItem>> fetchSizes() async {
    final res = await _client
        .from('sizes')
        .select('id, number')
        .isFilter('deleted_at', null)
        .order('number');
    return (res as List)
        .map((e) => StockLookupItem(
        id: e['id'] as String, label: e['number'] as String))
        .toList();
  }

  Future<List<StockLookupItem>> fetchBrands() async {
    final res = await _client
        .from('brands')
        .select('id, name')
        .isFilter('deleted_at', null)
        .order('name');
    return (res as List)
        .map((e) => StockLookupItem(
        id: e['id'] as String, label: e['name'] as String))
        .toList();
  }

  Future<List<StockLookupItem>> fetchCompanies() async {
    final res = await _client
        .from('companies')
        .select('id, name')
        .isFilter('deleted_at', null)
        .order('name');
    return (res as List)
        .map((e) => StockLookupItem(
        id: e['id'] as String, label: e['name'] as String))
        .toList();
  }

  Future<List<StockLookupItem>> fetchColors() async {
    final res = await _client
        .from('colors')
        .select('id, name')
        .isFilter('deleted_at', null)
        .order('name');
    return (res as List)
        .map((e) => StockLookupItem(
        id: e['id'] as String, label: e['name'] as String))
        .toList();
  }

  Future<List<StockLookupItem>> fetchCategories() async {
    final res = await _client
        .from('categories')
        .select('id, name')
        .isFilter('deleted_at', null)
        .order('name');
    return (res as List)
        .map((e) => StockLookupItem(
        id: e['id'] as String, label: e['name'] as String))
        .toList();
  }

  Future<List<StockLookupItem>> fetchTypes() async {
    final res = await _client
        .from('types')
        .select('id, name')
        .isFilter('deleted_at', null)
        .order('name');
    return (res as List)
        .map((e) => StockLookupItem(
        id: e['id'] as String, label: e['name'] as String))
        .toList();
  }
}

final stockLookupDatasourceProvider = Provider<StockLookupDatasource>(
  (ref) => StockLookupDatasource(Supabase.instance.client),
);

final stockProductsProvider = FutureProvider<List<StockLookupItem>>(
    (ref) => ref.read(stockLookupDatasourceProvider).fetchProducts());
final stockSizesProvider = FutureProvider<List<StockLookupItem>>(
    (ref) => ref.read(stockLookupDatasourceProvider).fetchSizes());
final stockBrandsProvider = FutureProvider<List<StockLookupItem>>(
    (ref) => ref.read(stockLookupDatasourceProvider).fetchBrands());
final stockCompaniesProvider = FutureProvider<List<StockLookupItem>>(
    (ref) => ref.read(stockLookupDatasourceProvider).fetchCompanies());
final stockColorsProvider = FutureProvider<List<StockLookupItem>>(
    (ref) => ref.read(stockLookupDatasourceProvider).fetchColors());
final stockCategoriesProvider = FutureProvider<List<StockLookupItem>>(
    (ref) => ref.read(stockLookupDatasourceProvider).fetchCategories());
final stockTypesProvider = FutureProvider<List<StockLookupItem>>(
    (ref) => ref.read(stockLookupDatasourceProvider).fetchTypes());
