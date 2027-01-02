import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase Realtime — ek table par koi bhi insert/update/delete hote hi
/// naya value emit hota hai. List providers isay `ref.watch` karte hain
/// (ya StateNotifier ke liye `ref.listen`), taake doosre user ka kaam
/// (naya assignment, return, claim, payment, accept/reject) bina Refresh
/// dabaye screen par aa jaye.
///
/// Payload use nahi hota — sirf "kuch badla" ka signal hai; data wahi
/// filtered query dobara laati hai.
///
/// WARNING: yeh provider table ki SAARI branches ke events sunta hai. Jo
/// table branch-wise hai (stock, salary...) uske liye
/// [filteredTableChangesProvider] use karein, warna 9 branches ki har sale
/// har client par reload chala deti hai.
///
/// Table ka `supabase_realtime` publication mein hona zaroori hai
/// (core/service/realtime/realtime_migration.sql).
final tableChangesProvider = StreamProvider.family<int, String>((ref, table) {
  final client = Supabase.instance.client;
  final controller = StreamController<int>();
  var tick = 0;
  // Ek save mein kai rows (header + items) aati hain — burst ko ek signal
  // mein samet do taake list baar baar reload na ho.
  Timer? debounce;

  final channel = client
      .channel('table-changes:$table')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) {
          debounce?.cancel();
          debounce = Timer(const Duration(milliseconds: 400), () {
            if (!controller.isClosed) controller.add(++tick);
          });
        },
      )
      .subscribe();

  ref.onDispose(() {
    debounce?.cancel();
    client.removeChannel(channel);
    controller.close();
  });

  return controller.stream;
});

/// Family key for [filteredTableChangesProvider]. A record, so two widgets
/// asking for the same table + column + value share ONE channel.
typedef TableFilterKey = ({String table, String column, String value});

/// Same "something changed" tick as [tableChangesProvider], but the server
/// only sends rows where `column = value` (e.g. `branch_id = <my branch>`).
/// Other branches' events never reach this client.
///
/// Note: Supabase cannot apply a filter to DELETE events — those are
/// delivered to everyone, so a tick may also fire for another branch's
/// delete. That is rare and only costs one refresh.
final filteredTableChangesProvider =
    StreamProvider.family<int, TableFilterKey>((ref, key) {
      final client = Supabase.instance.client;
      final controller = StreamController<int>();
      var tick = 0;
      Timer? debounce;

      // Empty value (logged out / no branch) must not subscribe to
      // `column=eq.` — it would be an invalid uuid filter.
      if (key.value.isEmpty) {
        ref.onDispose(controller.close);
        return controller.stream;
      }

      final channel = client
          .channel('table-changes:${key.table}:${key.column}:${key.value}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: key.table,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: key.column,
              value: key.value,
            ),
            callback: (_) {
              debounce?.cancel();
              debounce = Timer(const Duration(milliseconds: 400), () {
                if (!controller.isClosed) controller.add(++tick);
              });
            },
          )
          .subscribe();

      ref.onDispose(() {
        debounce?.cancel();
        client.removeChannel(channel);
        controller.close();
      });

      return controller.stream;
    });
