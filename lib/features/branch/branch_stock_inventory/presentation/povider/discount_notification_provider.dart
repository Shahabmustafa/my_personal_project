import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../auth/presentation/providers/auth_provider.dart';
import '../../../shared/current_branch_provider.dart';

/// [id] se do ek jaise message bhi alag notification ginte hain.
typedef DiscountNotice = ({String id, String message});

/// Head office ke article discount ki notifications: app khuli ho to foran,
/// aur band thi to dashboard kholne par woh jo abhi tak nahi dikhin.
final discountNotificationProvider =
    StreamProvider.autoDispose<DiscountNotice>((ref) {
      final branchId = ref.watch(currentBranchIdProvider);
      final userId = ref.watch(authProvider.select((s) => s.user?.id ?? ''));
      final controller = StreamController<DiscountNotice>();
      if (branchId.isEmpty || userId.isEmpty) return controller.stream;

      final client = Supabase.instance.client;
      // Har user ka apna "yahan tak dekh liya" — server ke time se.
      final seenKey = 'discount_seen_${userId}_$branchId';
      final shown = <String>{};
      var seen = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

      Future<void> show(Map<String, dynamic> row) async {
        final id = '${row['id']}';
        if (controller.isClosed || !shown.add(id)) return;
        controller.add((id: id, message: '${row['message']}'));
        final at = DateTime.tryParse('${row['created_at']}')?.toUtc();
        if (at == null || !at.isAfter(seen)) return;
        seen = at;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(seenKey, at.toIso8601String());
      }

      Future<void> showMissed() async {
        try {
          final prefs = await SharedPreferences.getInstance();
          // Pehli baar: sirf pichle 3 din ki.
          seen =
              DateTime.tryParse(prefs.getString(seenKey) ?? '')?.toUtc() ??
              DateTime.now().toUtc().subtract(const Duration(days: 3));
          final rows = await client
              .from('discount_notifications')
              .select('id, product_id, message, created_at')
              .eq('branch_id', branchId)
              .gt('created_at', seen.toIso8601String())
              .order('created_at', ascending: false)
              .limit(50);
          // Ek article ki sirf sab se nayi baat; zyada se zyada 3 cards.
          final articles = <String>{};
          final latest = [
            for (final r in rows)
              if (articles.add('${r['product_id']}')) r,
          ];
          for (final r in latest.take(3).toList().reversed) {
            await show(r);
          }
          if (latest.length > 3) {
            await show({
              'id': 'more-${latest.first['id']}',
              'message':
                  '${latest.length - 3} more articles have new discounts',
            });
          }
        } catch (e) {
          // Notification na aaye to dashboard na ruke.
          debugPrint('Discount notifications: $e');
        }
      }

      final channel = client
          .channel('article-discount:$branchId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'discount_notifications',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'branch_id',
              value: branchId,
            ),
            callback: (payload) => show(payload.newRecord),
          )
          .subscribe();
      showMissed();

      ref.onDispose(() {
        client.removeChannel(channel);
        controller.close();
      });
      return controller.stream;
    });
