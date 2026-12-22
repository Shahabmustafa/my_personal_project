import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/widget/dash_charts.dart' show fullNum;
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/core/widget/logout_dialog.dart';

import '../../../../auth/presentation/providers/auth_provider.dart';
import '../../../../auth/presentation/screens/login_screen.dart';
import '../../../../branch/attendance/presentation/screens/my_attendance_screen.dart';
import '../providers/salesman_profile_provider.dart';

const _muted = Color(0xFF6B7280);
const _border = Color(0xFFDDE0E6);

const _months = [
  '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

class SalesmanProfileScreen extends ConsumerWidget {
  const SalesmanProfileScreen({super.key});

  void _open(BuildContext context, Widget screen) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(appBar: AppBar(), body: screen),
    ),
  );

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    if (!await confirmLogout(context)) return;
    await ref.read(authProvider.notifier).logout();
    if (context.mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final profile = ref.watch(salesmanProfileProvider);
    final history = ref.watch(salesmanSalaryHistoryProvider);
    final branch = profile.asData?.value?.branchName ?? '';

    Widget link(String label, IconData icon, Widget screen) => ListTile(
      dense: true,
      leading: Icon(icon, size: 20),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: () => _open(context, screen),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(salesmanProfileProvider);
          await ref.read(salesmanProfileProvider.future);
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  user?.username ?? '',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  [
                    user?.roleDisplayName ?? '',
                    branch,
                    user?.email ?? '',
                    user?.phoneNumber ?? '',
                  ].where((t) => t.isNotEmpty).join('  ·  '),
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
                const SizedBox(height: 16),
                profile.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(32),
                    child: AppLoading(),
                  ),
                  error: (e, _) => ErrorView(
                    error: e,
                    onRetry: () => ref.invalidate(salesmanProfileProvider),
                  ),
                  data: (s) => _Section(
                    title: 'This month',
                    children: s == null
                        ? const [
                            _Line('No salary record has been set yet', ''),
                          ]
                        : [
                            _Line('Salary', 'Rs ${fullNum(s.salary)}'),
                            _Line(
                              'Commission',
                              '${s.commissionPercent.toStringAsFixed(1)}%',
                            ),
                            _Line('Total sales', 'Rs ${fullNum(s.totalSales)}'),
                            _Line(
                              'Total returns',
                              'Rs ${fullNum(s.totalSalesReturn)}',
                            ),
                            _Line('Net sale', 'Rs ${fullNum(s.netSale)}'),
                            _Line('Net salary', 'Rs ${fullNum(s.netSalary)}'),
                          ],
                  ),
                ),
                const SizedBox(height: 16),
                _Section(
                  title: 'My records',
                  children: [
                    link(
                      'My Attendance',
                      Icons.access_time,
                      const MyAttendanceScreen(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _Section(
                  title: 'Salary history',
                  children: history.when(
                    loading: () => const [_Line('Loading...', '')],
                    error: (e, _) => [
                      ErrorView(
                        error: e,
                        onRetry: () =>
                            ref.invalidate(salesmanSalaryHistoryProvider),
                      ),
                    ],
                    data: (list) => list.isEmpty
                        ? const [_Line('No past records', '')]
                        : [
                            for (final h in list)
                              _Line(
                                '${_months[h.periodMonth.month]} '
                                    '${h.periodMonth.year}',
                                'Rs ${fullNum(h.netSalary)}',
                              ),
                          ],
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => _logout(context, ref),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade200),
                  ),
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Logout'),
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
  final List<Widget> children;
  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: const BorderSide(color: _border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: _border),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final String value;
  const _Line(this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
