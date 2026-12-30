import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:safishoe_app/core/utils/date_format.dart' as dfmt;
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/app_loading.dart';
import '../../data/models/bank_entry_model.dart';
import '../providers/bank_providers.dart';

/// Ek bank account ki saari transactions + total received.
String _rs(double v) => 'Rs. ${v.toStringAsFixed(0)}';

/// Summary + transactions table — dialog aur screen dono mein use hota hai.
class BankTransactionsPanel extends ConsumerWidget {
  final BankEntryModel entry;

  /// Optional date range (inclusive, local days). Null = koi limit nahi.
  final DateTime? from;
  final DateTime? to;
  const BankTransactionsPanel({
    super.key,
    required this.entry,
    this.from,
    this.to,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(bankTransactionsProvider(entry.id));
    return async.when(
      loading: () => const SizedBox(height: 160, child: AppLoading()),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text(friendlyError(e)),
      ),
      data: (all) {
        final txns = all.where((t) {
          final l = t.date.toLocal();
          final d = DateTime(l.year, l.month, l.day);
          if (from != null &&
              d.isBefore(DateTime(from!.year, from!.month, from!.day))) {
            return false;
          }
          if (to != null && d.isAfter(DateTime(to!.year, to!.month, to!.day))) {
            return false;
          }
          return true;
        }).toList();
        double received = 0, refunded = 0;
        for (final t in txns) {
          t.isCredit ? received += t.amount : refunded += t.amount;
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _Stat('Total Received', _rs(received), const Color(0xFF2E7D32)),
                _Stat('Refunded', _rs(refunded), Colors.redAccent),
                _Stat(
                  'Net from Transactions',
                  _rs(received - refunded),
                  AppColors.lightPrimary,
                ),
                _Stat(
                  'Current Balance',
                  _rs(entry.openingBalance),
                  const Color(0xFF2D2D3A),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              color: AppColors.lightPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: const Row(
                children: [
                  Expanded(flex: 3, child: _H('Date')),
                  Expanded(flex: 2, child: _H('Type')),
                  Expanded(flex: 3, child: _H('Reference')),
                  Expanded(flex: 2, child: _H('Amount', right: true)),
                ],
              ),
            ),
            Flexible(
              child: txns.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          'No transactions found',
                          style: TextStyle(color: Color(0xFF8A8FA3)),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: txns.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, color: Color(0xFFE7E9F0)),
                      itemBuilder: (_, i) {
                        final t = txns[i];
                        final c = t.isCredit
                            ? const Color(0xFF2E7D32)
                            : Colors.redAccent;
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  dfmt.fmtDateTime(t.date),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  t.type,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  t.reference,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  '${t.isCredit ? '+' : '-'} ${_rs(t.amount)}',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: c,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _H extends StatelessWidget {
  final String text;
  final bool right;
  const _H(this.text, {this.right = false});

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: right ? TextAlign.right : TextAlign.left,
    style: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: Colors.white,
    ),
  );
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Stat(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    ),
  );
}
