import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../shared/current_branch_provider.dart';
import '../../data/model/branch_stock_model.dart';
import 'branch_stock_provider.dart' show branchStockRepositoryProvider;

/// Single in-memory copy of the logged-in branch's stock (product selectors
/// of sale / return / exchange / claim / transfer screens all read this).
///
/// Rules:
///  * The whole stock is downloaded ONCE per session, and again only when the
///    branch changes, on a manual refresh (`ref.invalidate`), or once after a
///    realtime reconnect (throttled).
///  * A load that is already running is reused — a second one never starts.
///  * ONE realtime channel, filtered server-side by `branch_id`. Each event
///    updates only that row in memory. Realtime payloads carry no joined names,
///    so an existing row keeps its names; an unknown row (or one whose
///    product/size/colour/... changed) is fetched by id (batched).
///  * After our own save, call [refreshRows] with the affected row ids.
///  * On logout / branch change the cache and channel are dropped, so the old
///    branch's stock is never served.
///
/// The cache is only for display. The database stays the final authority:
/// `sync_sale_to_branch_stock` decrements atomically and
/// `branch_stock_inventory.quantity >= 0` is a CHECK constraint, so a stale
/// cache can never oversell.
class BranchStockStore extends AsyncNotifier<List<BranchStockModel>> {
  /// Minimum gap between two full reloads triggered by a realtime reconnect.
  static const _reconnectReloadGap = Duration(seconds: 30);

  /// Burst of realtime inserts is merged into one by-id fetch.
  static const _fetchDebounce = Duration(milliseconds: 300);

  final Map<String, BranchStockModel> _rows = {};
  final Set<String> _pendingIds = {};

  Future<List<BranchStockModel>>? _inflight;
  String? _inflightBranch;
  String _branchId = '';
  String? _loadedBranch;
  DateTime? _lastFullLoad;
  Timer? _fetchTimer;
  RealtimeChannel? _channel;
  int _channelSeq = 0;

  @override
  Future<List<BranchStockModel>> build() async {
    final branchId = ref.watch(currentBranchIdProvider);
    ref.onDispose(_teardown);

    if (branchId != _branchId) {
      // Branch switched (or logout): nothing of the old branch may survive.
      _rows.clear();
      _loadedBranch = null;
      _lastFullLoad = null;
      _pendingIds.clear();
    }
    _branchId = branchId;
    if (branchId.isEmpty) return <BranchStockModel>[];

    _subscribe(branchId);
    return _loadAll(branchId);
  }

  /// Rows of the current branch, or empty while another branch's data would
  /// be the only thing in memory. Safe to read synchronously.
  List<BranchStockModel> get currentRows =>
      _loadedBranch != null && _loadedBranch == _branchId
      ? _rows.values.toList()
      : <BranchStockModel>[];

  // ── Full load (shared Future) ───────────────────────────────────────────

  Future<List<BranchStockModel>> _loadAll(String branchId) {
    final running = _inflight;
    if (running != null && _inflightBranch == branchId) return running;

    late final Future<List<BranchStockModel>> f;
    f = ref
        .read(branchStockRepositoryProvider)
        .getBranchStock(branchId)
        .then((list) {
          // Branch changed / provider disposed while downloading: drop it.
          if (!ref.mounted || _branchId != branchId) return list;
          _rows
            ..clear()
            ..addEntries(list.map((e) => MapEntry(e.id, e)));
          _loadedBranch = branchId;
          _lastFullLoad = DateTime.now();
          return _rows.values.toList();
        })
        .whenComplete(() {
          if (identical(_inflight, f)) {
            _inflight = null;
            _inflightBranch = null;
          }
        });
    _inflight = f;
    _inflightBranch = branchId;
    return f;
  }

  // ── Realtime ────────────────────────────────────────────────────────────

  void _subscribe(String branchId) {
    _removeChannel();
    var subscribedOnce = false;
    _channel = Supabase.instance.client
        .channel('branch-stock:$branchId:${_channelSeq++}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'branch_stock_inventory',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'branch_id',
            value: branchId,
          ),
          callback: _onChange,
        )
        .subscribe((status, _) {
          if (status != RealtimeSubscribeStatus.subscribed) return;
          // First "subscribed" is the initial join (we just loaded). Later
          // ones are reconnects: events may have been missed -> reload once.
          if (subscribedOnce) _reloadAfterReconnect(branchId);
          subscribedOnce = true;
        });
  }

  void _removeChannel() {
    final ch = _channel;
    _channel = null;
    if (ch != null) Supabase.instance.client.removeChannel(ch);
  }

  void _teardown() {
    _fetchTimer?.cancel();
    _fetchTimer = null;
    _removeChannel();
  }

  void _onChange(PostgresChangePayload p) {
    if (!ref.mounted || _loadedBranch != _branchId) return;

    if (p.eventType == PostgresChangeEvent.delete) {
      final id = p.oldRecord['id']?.toString();
      if (id != null && _rows.remove(id) != null) _publish();
      return;
    }

    final rec = p.newRecord;
    final id = rec['id']?.toString();
    if (id == null) return;

    final existing = _rows[id];
    if (existing == null || _attributesChanged(existing, rec)) {
      _queueFetch(id);
      return;
    }

    final updatedAt = DateTime.tryParse('${rec['updated_at']}');
    if (updatedAt != null && updatedAt.isBefore(existing.updatedAt)) return;

    _rows[id] = existing.copyWith(
      quantity: _toInt(rec['quantity'], existing.quantity),
      salePrice: _toDouble(rec['sale_price'], existing.salePrice),
      purchasePrice: _toDouble(rec['purchase_price'], existing.purchasePrice),
      discount: _toDouble(rec['discount'], existing.discount),
      updatedAt: updatedAt,
    );
    _publish();
  }

  /// Names come from joins, so a changed product/size/colour/brand/category/
  /// type id means the cached names are stale -> refetch that one row.
  bool _attributesChanged(BranchStockModel e, Map<String, dynamic> r) =>
      r['product_id'] != e.productId ||
      r['size_id'] != e.sizeId ||
      r['color_id'] != e.colorId ||
      r['brand_id'] != e.brandId ||
      r['category_id'] != e.categoryId ||
      r['type_id'] != e.typeId;

  static int _toInt(dynamic v, int fallback) =>
      v is num ? v.toInt() : int.tryParse('$v') ?? fallback;

  static double _toDouble(dynamic v, double fallback) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? fallback;

  void _queueFetch(String id) {
    _pendingIds.add(id);
    _fetchTimer ??= Timer(_fetchDebounce, () {
      _fetchTimer = null;
      final ids = _pendingIds.toList();
      _pendingIds.clear();
      refreshRows(ids);
    });
  }

  Future<void> _reloadAfterReconnect(String branchId) async {
    final last = _lastFullLoad;
    if (last != null && DateTime.now().difference(last) < _reconnectReloadGap) {
      return;
    }
    try {
      await _loadAll(branchId);
      _publish();
    } catch (_) {
      // Keep serving the cached rows; the next event or manual refresh
      // will correct them.
    }
  }

  // ── Public API ──────────────────────────────────────────────────────────

  /// Fetch ONLY these rows (by `branch_stock_inventory.id`) and merge them.
  /// Use after our own sale / transfer / return instead of a full reload.
  /// A requested id that no longer exists is removed from the cache.
  Future<void> refreshRows(Iterable<String> ids) async {
    final wanted = ids.where((e) => e.isNotEmpty).toSet();
    final branchId = _branchId;
    if (wanted.isEmpty || branchId.isEmpty || _loadedBranch != branchId) {
      return;
    }
    try {
      final fresh = await ref
          .read(branchStockRepositoryProvider)
          .getBranchStockByIds(branchId, wanted);
      if (!ref.mounted || _branchId != branchId) return;

      final found = {for (final r in fresh) r.id: r};
      var hasNew = false;
      for (final id in wanted) {
        final row = found[id];
        if (row == null) {
          _rows.remove(id);
        } else {
          if (!_rows.containsKey(id)) hasNew = true;
          _rows[id] = row;
        }
      }
      if (hasNew) _resort();
      _publish();
    } catch (_) {
      // Realtime (or the next refresh) will bring the row in sync.
    }
  }

  /// Keep the same order as the full load: created_at desc, id asc.
  void _resort() {
    final sorted = _rows.values.toList()
      ..sort((a, b) {
        final c = b.createdAt.compareTo(a.createdAt);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    _rows
      ..clear()
      ..addEntries(sorted.map((e) => MapEntry(e.id, e)));
  }

  void _publish() {
    if (!ref.mounted) return;
    state = AsyncData(_rows.values.toList());
  }
}

/// The shared branch stock. `ref.invalidate(branchStockCacheProvider)` is the
/// manual refresh (a running load is reused, never doubled).
///
/// `retry` is off: Riverpod 3's automatic retry would hammer the server with
/// up to 10 full downloads after one failure; the UI has a retry button.
final branchStockCacheProvider =
    AsyncNotifierProvider<BranchStockStore, List<BranchStockModel>>(
      BranchStockStore.new,
      retry: (_, _) => null,
    );
