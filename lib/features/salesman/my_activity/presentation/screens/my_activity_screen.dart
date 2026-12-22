import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/utils/date_format.dart' as dfmt;
import 'package:safishoe_app/core/widget/dash_charts.dart' show fullNum;
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';

import '../../../../superadmin/overview/presentation/widgets/admin_dashboard_charts.dart'
    show dashboardDate, pickDashboardRange;
import '../../../profile/presentation/providers/salesman_profile_provider.dart';
import '../providers/date_in_range.dart';
import '../providers/my_activity_provider.dart';
import 'my_exchanges_screen.dart';
import 'my_returns_screen.dart';
import 'my_sales_screen.dart';

const _muted = Color(0xFF6B7280);
const _border = Color(0xFFDDE0E6);

/// Har hisse mein itni latest rows; poori list "View all" se.
const _preview = 5;

typedef _Row = ({String number, DateTime date, String amount});

/// Salesman ki apni sale, return aur exchange — teeno ek hi screen par.
class MyActivityScreen extends ConsumerStatefulWidget {
  const MyActivityScreen({super.key});

  @override
  ConsumerState<MyActivityScreen> createState() => _MyActivityScreenState();
}

class _MyActivityScreenState extends ConsumerState<MyActivityScreen> {
  /// null = saari tareekhein.
  DateTimeRange? _range;

  Future<void> _pickDate({required bool isStart}) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await pickDashboardRange(
      context,
      current: _range ?? DateTimeRange(start: today, end: today),
      isStart: isStart,
    );
    if (picked != null && mounted) setState(() => _range = picked);
  }

  Widget _dateButton(String label, DateTime? date, {required bool isStart}) =>
      Expanded(
        child: OutlinedButton.icon(
          onPressed: () => _pickDate(isStart: isStart),
          icon: const Icon(Icons.calendar_today_outlined, size: 16),
          label: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              date == null ? label : '$label: ${dashboardDate(date)}',
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final sales = ref.watch(mySalesProvider);
    final returns = ref.watch(myReturnsProvider);
    final exchanges = ref.watch(myExchangesProvider);

    void reload() {
      ref.invalidate(salesmanProfileProvider);
      ref.invalidate(mySalesProvider);
      ref.invalidate(myReturnsProvider);
      ref.invalidate(myExchangesProvider);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: RefreshIndicator(
        onRefresh: () async {
          reload();
          await ref.read(mySalesProvider.future);
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'My Activity',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    RefreshIconButton(onRefresh: reload),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _dateButton('From', range?.start, isStart: true),
                    const SizedBox(width: 8),
                    _dateButton('To', range?.end, isStart: false),
                    if (range != null)
                      IconButton(
                        tooltip: 'Clear dates',
                        onPressed: () => setState(() => _range = null),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _Section(
                  title: 'Sales',
                  rows: sales.whenData(
                    (list) => [
                      for (final s in list)
                        if (dateInRange(s.createdAt, range))
                        (
                          number: s.invoiceNumber,
                          date: s.createdAt,
                          amount: 'Rs ${fullNum(s.totalAmount)}',
                        ),
                    ],
                  ),
                  all: MySalesScreen(range: range),
                  hasOwnAppBar: true,
                  filtered: range != null,
                  onRetry: reload,
                ),
                const SizedBox(height: 20),
                _Section(
                  title: 'Returns',
                  rows: returns.whenData(
                    (list) => [
                      for (final r in list)
                        if (dateInRange(r.createdAt, range))
                        (
                          number: r.returnNumber,
                          date: r.createdAt,
                          amount: 'Rs ${fullNum(r.totalAmount)}',
                        ),
                    ],
                  ),
                  all: MyReturnsScreen(range: range),
                  filtered: range != null,
                  onRetry: reload,
                ),
                const SizedBox(height: 20),
                _Section(
                  title: 'Exchanges',
                  rows: exchanges.whenData(
                    (list) => [
                      for (final x in list)
                        if (dateInRange(x.createdAt, range))
                        (
                          number: x.exchangeNumber,
                          date: x.createdAt,
                          amount:
                              '${x.differenceLabel} '
                              'Rs ${fullNum(x.differenceAmount.abs())}',
                        ),
                    ],
                  ),
                  all: MyExchangesScreen(range: range),
                  filtered: range != null,
                  onRetry: reload,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final AsyncValue<List<_Row>> rows;
  final Widget all;
  final bool filtered;
  final VoidCallback onRetry;

  /// [all] khud AppBar rakhta ho to upar se doosra na lagayein.
  final bool hasOwnAppBar;

  const _Section({
    required this.title,
    required this.rows,
    required this.all,
    required this.filtered,
    required this.onRetry,
    this.hasOwnAppBar = false,
  });

  @override
  Widget build(BuildContext context) {
    final count = rows.asData?.value.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                count == null ? title : '$title ($count)',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if ((count ?? 0) > _preview)
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => hasOwnAppBar
                        ? all
                        : Scaffold(appBar: AppBar(), body: all),
                  ),
                ),
                child: const Text('View all'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _border),
          ),
          child: rows.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(20),
              child: AppLoading(),
            ),
            error: (e, _) => ErrorView(error: e, onRetry: onRetry),
            data: (list) => list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      filtered
                          ? 'No ${title.toLowerCase()} on these dates'
                          : 'No ${title.toLowerCase()} yet',
                      style: const TextStyle(fontSize: 13, color: _muted),
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < list.length && i < _preview; i++) ...[
                        if (i > 0) const Divider(height: 1, color: _border),
                        _line(list[i]),
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _line(_Row r) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r.number,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                dfmt.fmtDateTime(r.date),
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          r.amount,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
