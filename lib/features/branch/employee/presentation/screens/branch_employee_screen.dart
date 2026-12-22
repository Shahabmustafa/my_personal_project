import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../superadmin/employee_salary/data/models/employee_salary_model.dart';
import '../../../../superadmin/employee_salary/presentation/providers/employee_salary_providers.dart';

import '../providers/employee_detail_provider.dart';
import '../../../shared/current_branch_provider.dart';
import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/widget/assign_filter_dialog.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/error_view.dart' as shared;

const _primary = AppColors.lightPrimary;

/// Widths screen ki nahi, sidebar ke baad bachi jagah ki hain.
const _cardsBelow = 700.0; // is se tang: table ki jagah cards
const _tableMinWidth = 920.0; // table is se tang nahi hoti (side scroll)
const _panelWidth = 380.0;
// Itni jagah ho tab hi detail panel table ke saath, warna us ke upar.
const _sideBySideFrom = _tableMinWidth + _panelWidth + 48;

// Table columns — header aur rows dono yahi flex use karte hain.
const _fName = 30, _fRole = 22, _fSalary = 21, _fPct = 14;
const _fCommission = 22, _fSale = 23, _fNet = 23;

/// Dedicated, read-only employee list for a branch — sourced entirely from
/// `employee_salary` (name/role via its join, plus salary/commission/sale/
/// return figures), NOT from the `users`/`user_branches` tables. An
/// employee only shows up here once a salary record exists for them in
/// this branch.
class BranchEmployeeScreen extends ConsumerStatefulWidget {
  const BranchEmployeeScreen({super.key});

  @override
  ConsumerState<BranchEmployeeScreen> createState() =>
      _BranchEmployeeScreenState();
}

class _BranchEmployeeScreenState extends ConsumerState<BranchEmployeeScreen> {
  String _searchQuery = '';
  EmployeeSalaryModel? _selected;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTimeRange _thisMonth() {
    final n = DateTime.now();
    return DateTimeRange(start: DateTime(n.year, n.month, 1), end: _day(n));
  }

  /// Default: current month (1 tareekh se aaj tak).
  DateTimeRange _range = _thisMonth();

  bool get _isThisMonth {
    final m = _thisMonth();
    return _range.start == m.start && _range.end == m.end;
  }

  String get _rangeLabel {
    String f(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    return _isThisMonth
        ? 'This month'
        : '${f(_range.start)} - ${f(_range.end)}';
  }

  Future<void> _openFilterDialog() async {
    final r = await showAssignFilterDialog(
      context,
      branchLabel: 'Branch',
      allLabel: 'This branch',
      branches: const {},
      showBranch: false,
      current: (
        branch: null,
        branch2: null,
        from: _range.start,
        to: _range.end,
      ),
    );
    if (r == null || !mounted) return;
    final today = _day(DateTime.now());
    // Dates clear ho jayein to default (current month) par wapas.
    var from = r.from == null ? null : _day(r.from!);
    var to = r.to == null ? null : _day(r.to!);
    if (from == null && to == null) return _resetRange();
    to ??= today;
    from ??= DateTime(to.year, to.month, 1);
    if (to.isAfter(today)) to = today;
    if (from.isAfter(to)) from = to;
    setState(() {
      _range = DateTimeRange(start: from!, end: to!);
      _selected = null;
    });
  }

  void _resetRange() => setState(() {
    _range = _thisMonth();
    _selected = null;
  });

  /// Default (this month) mein employee_salary ke stored totals; doosri
  /// range mein transactions se nikale gaye totals.
  EmployeeSalaryModel _forRange(
    EmployeeSalaryModel e,
    Map<String, EmployeeRangeTotals>? totals,
  ) {
    if (_isThisMonth || totals == null) return e;
    final t = totals[e.id] ?? (sales: 0.0, returns: 0.0);
    return EmployeeSalaryModel(
      id: e.id,
      userId: e.userId,
      userName: e.userName,
      userRole: e.userRole,
      branchId: e.branchId,
      branchName: e.branchName,
      salary: e.salary,
      commissionPercent: e.commissionPercent,
      totalSales: t.sales,
      totalSalesReturn: t.returns,
      netSalary: e.salary + (t.sales - t.returns) * e.commissionPercent / 100,
      createdAt: e.createdAt,
    );
  }

  void _select(EmployeeSalaryModel e) {
    if (MediaQuery.of(context).size.width < 768) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          builder: (_, c) => SingleChildScrollView(
            controller: c,
            child: _EmployeeDetailPanel(
              employee: e,
              from: _range.start,
              to: _range.end,
            ),
          ),
        ),
      );
    } else {
      setState(() => _selected = e);
    }
  }

  /// Chune hue employee ki detail ka card (close button ke saath).
  Widget _panel(EmployeeSalaryModel sel) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.zero,
      border: Border.all(color: const Color(0xFFE7E9F0)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1A1B1F3B),
          blurRadius: 20,
          offset: Offset(-4, 0),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.zero,
      child: Stack(
        children: [
          SingleChildScrollView(
            child: _EmployeeDetailPanel(
              key: ValueKey('${sel.userId}${_range.start}${_range.end}'),
              employee: sel,
              from: _range.start,
              to: _range.end,
            ),
          ),
          Positioned(
            top: 6,
            right: 6,
            child: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close, size: 20),
              onPressed: () => setState(() => _selected = null),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final salariesAsync = ref.watch(employeeSalariesForBranchProvider);
    final totalsAsync = _isThisMonth
        ? null
        : ref.watch(
            employeeRangeTotalsProvider((
              branchId: ref.watch(currentBranchIdProvider),
              from: _range.start,
              to: _range.end,
            )),
          );

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Employees',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${salariesAsync.value?.length ?? 0} employee${(salariesAsync.value?.length ?? 0) == 1 ? '' : 's'} in this branch · $_rangeLabel',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF8A8FA3),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Badge(
                    isLabelVisible: !_isThisMonth,
                    label: const Text('1'),
                    child: OutlinedButton.icon(
                      onPressed: _openFilterDialog,
                      icon: const AppIcon(AppIcons.filterAltOutlined, size: 18),
                      label: const Text('Filter'),
                    ),
                  ),
                ),
                Tooltip(
                  message: 'Refresh',
                  child: InkWell(
                    onTap: () =>
                        ref.invalidate(employeeSalariesForBranchProvider),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE7E9F0)),
                      ),
                      child: const AppIcon(
                        AppIcons.refresh,
                        color: _primary,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Search ──────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: TextField(
                    cursorHeight: 16,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: _searchDecor('Search by name or role...'),
                  ),
                ),
              ],
            ),
          ),

          // ── Content ─────────────────────────────────────────────────
          Expanded(
            child: (totalsAsync?.isLoading ?? false)
                ? const AppLoading()
                : (totalsAsync?.hasError ?? false)
                ? _ErrorView(
                    message: friendlyError(totalsAsync!.error),
                    onRetry: () => ref.invalidate(employeeRangeTotalsProvider),
                  )
                : salariesAsync.when(
                    loading: () =>
                        const AppLoading(),
                    error: (e, _) => _ErrorView(
                      message: friendlyError(e),
                      onRetry: () =>
                          ref.invalidate(employeeSalariesForBranchProvider),
                    ),
                    data: (salaries) {
                      // Har employee ki is branch ki sab se recent salary entry
                      // (create hone par history rakhi ja sakti hai — yahan
                      // sirf current/latest snapshot dikhana hai).
                      final latestByUser = <String, EmployeeSalaryModel>{};
                      for (final s in salaries) {
                        latestByUser.putIfAbsent(s.userId, () => s);
                      }

                      final q = _searchQuery.toLowerCase();
                      final totals = totalsAsync?.value;
                      final filtered = latestByUser.values
                          .map((e) => _forRange(e, totals))
                          .where((s) {
                            return s.userName.toLowerCase().contains(q) ||
                                s.userRole.toLowerCase().contains(q);
                          })
                          .toList();

                      if (filtered.isEmpty) return const _EmptyView();
                      return LayoutBuilder(
                        builder: (context, box) {
                          if (box.maxWidth < _cardsBelow) {
                            return _MobileList(
                              entries: filtered,
                              onTap: _select,
                            );
                          }
                          final sel = _selected;
                          final table = _DesktopTable(
                            entries: filtered,
                            selectedUserId: sel?.userId,
                            onTap: _select,
                          );
                          if (sel == null) return table;
                          if (box.maxWidth >= _sideBySideFrom) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: table),
                                Container(
                                  width: _panelWidth,
                                  margin: const EdgeInsets.fromLTRB(
                                    0,
                                    0,
                                    24,
                                    24,
                                  ),
                                  child: _panel(sel),
                                ),
                              ],
                            );
                          }
                          // Jagah kam: table apni width par rehti hai, panel upar.
                          return Stack(
                            children: [
                              Positioned.fill(child: table),
                              Positioned.fill(
                                child: GestureDetector(
                                  onTap: () => setState(() => _selected = null),
                                  child: Container(
                                    margin: const EdgeInsets.fromLTRB(
                                      24,
                                      0,
                                      24,
                                      24,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0x33101223),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 0,
                                bottom: 24,
                                right: 24,
                                width: _panelWidth,
                                child: _panel(sel),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Desktop Table ─────────────────────────────────────────────────────────

class _DesktopTable extends StatefulWidget {
  final List<EmployeeSalaryModel> entries;
  final String? selectedUserId;
  final void Function(EmployeeSalaryModel) onTap;
  const _DesktopTable({
    required this.entries,
    required this.onTap,
    this.selectedUserId,
  });

  @override
  State<_DesktopTable> createState() => _DesktopTableState();
}

class _DesktopTableState extends State<_DesktopTable> {
  final _hScroll = ScrollController();

  @override
  void dispose() {
    _hScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.zero,
          border: Border.all(color: const Color(0xFFE7E9F0)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.zero,
          child: LayoutBuilder(
            builder: (context, box) {
              final overflows = box.maxWidth < _tableMinWidth;
              return Scrollbar(
                controller: _hScroll,
                thumbVisibility: overflows,
                child: SingleChildScrollView(
                  controller: _hScroll,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: overflows ? _tableMinWidth : box.maxWidth,
                    height: box.maxHeight,
                    child: _table(),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _table() {
    return Column(
      children: [
        Container(
          color: AppColors.lightPrimary,
          child: const Row(
            children: [
              _TH('Name', flex: _fName),
              _TH('Role', flex: _fRole),
              _TH('Salary', flex: _fSalary, alignEnd: true),
              _TH('Comm %', flex: _fPct, alignEnd: true),
              _TH('Commission', flex: _fCommission, alignEnd: true),
              _TH('Sale', flex: _fSale, alignEnd: true),
              _TH('Net Salary', flex: _fNet, alignEnd: true),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: widget.entries.length,
            separatorBuilder: (_, __) =>
                const Divider(height: 1, color: Color(0xFFE7E9F0)),
            itemBuilder: (_, i) {
              final e = widget.entries[i];
              return Material(
                color: e.userId == widget.selectedUserId
                    ? const Color(0xFFEAEFFD)
                    : i.isEven
                    ? Colors.white
                    : const Color(0xFFFAFAFC),
                child: InkWell(
                  onTap: () => widget.onTap(e),
                  child: Row(
                    children: [
                      Expanded(
                        flex: _fName,
                        child: _TD(
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 15,
                                backgroundColor: const Color(0xFFE6E9F2),
                                child: Text(
                                  e.userName.isNotEmpty
                                      ? e.userName[0].toUpperCase()
                                      : '?',
                                  style: const TextStyle(
                                    color: _primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  e.userName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        flex: _fRole,
                        child: _TD(
                          child: _RoleBadge(role: _roleLabel(e.userRole)),
                        ),
                      ),
                      _amount(_fSalary, _rs(e.salary)),
                      _amount(
                        _fPct,
                        '${_fmtAmt(e.commissionPercent)}%',
                        color: const Color(0xFF8A8FA3),
                      ),
                      _amount(_fCommission, _rs(e.commissionAmount)),
                      _amount(_fSale, _rs(e.netSale), weight: FontWeight.w600),
                      _amount(
                        _fNet,
                        _rs(e.netSalary),
                        weight: FontWeight.w700,
                        color: _primary,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Raqam hamesha ek line mein — jagah kam ho to font chhota ho jata hai.
  Widget _amount(
    int flex,
    String text, {
    FontWeight weight = FontWeight.w400,
    Color? color,
  }) => Expanded(
    flex: flex,
    child: _TD(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(fontSize: 13, fontWeight: weight, color: color),
        ),
      ),
    ),
  );
}

// ── Mobile List ───────────────────────────────────────────────────────────

class _MobileList extends StatelessWidget {
  final List<EmployeeSalaryModel> entries;
  final void Function(EmployeeSalaryModel) onTap;
  const _MobileList({required this.entries, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: entries.length,
      itemBuilder: (_, i) {
        final e = entries[i];
        return InkWell(
          onTap: () => onTap(e),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE7E9F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFFEAEFFD),
                      child: Text(
                        e.userName.isNotEmpty
                            ? e.userName[0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                          color: _primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.userName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _RoleBadge(role: _roleLabel(e.userRole)),
                        ],
                      ),
                    ),
                    _statColumn(
                      'Salary',
                      _rs(e.salary),
                      const Color(0xFF2D2D3A),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFE7E9F0)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 24,
                  runSpacing: 10,
                  children: [
                    _statColumn(
                      'Commission (${_fmtAmt(e.commissionPercent)}%)',
                      _rs(e.commissionAmount),
                      const Color(0xFF2D2D3A),
                    ),
                    _statColumn(
                      'Sale',
                      _rs(e.netSale),
                      const Color(0xFF2D2D3A),
                    ),
                    _statColumn('Net Salary', _rs(e.netSalary), _primary),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statColumn(String label, String value, Color color) => Column(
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
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    ],
  );
}

// ── Shared widgets ──────────────────────────────────────────────────────────

class _TH extends StatelessWidget {
  final String text;
  final int flex;
  final bool alignEnd;
  const _TH(this.text, {this.flex = 1, this.alignEnd = false});

  @override
  Widget build(BuildContext context) => Expanded(
    flex: flex,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: alignEnd ? TextAlign.right : TextAlign.left,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.white,
          letterSpacing: 0.3,
        ),
      ),
    ),
  );
}

class _TD extends StatelessWidget {
  final Widget child;
  const _TD({required this.child});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    child: child,
  );
}

class _RoleBadge extends StatelessWidget {
  final String role;
  const _RoleBadge({required this.role});

  @override
  Widget build(BuildContext context) {
    // Align se badge text jitna hi chaura rehta hai (table cell ki poori
    // width nahi leta), aur text pill ke beech mein aata hai.
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      heightFactor: 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFEAEFFD),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          role,
          textAlign: TextAlign.center,
          maxLines: 1,
          style: const TextStyle(
            color: _primary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final Object? message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) =>
      shared.ErrorView(error: message, onRetry: onRetry);
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(AppIcons.peopleOutline, size: 48, color: Colors.grey[300]),
          const SizedBox(height: 12),
          const Text(
            'No employees found for this branch',
            style: TextStyle(color: Color(0xFF8A8FA3)),
          ),
          const SizedBox(height: 4),
          Text(
            'Add a salary record for an employee to see them here.',
            style: TextStyle(color: Colors.grey[400], fontSize: 12),
          ),
        ],
      ),
    );
  }
}

String _roleLabel(String role) {
  const map = {
    'superadmin': 'Super Admin',
    'manager': 'Manager',
    'supervisor': 'Supervisor',
    'warehouse_manager': 'WH Manager',
    'inventory_manager': 'Inv Manager',
    'cashier': 'Cashier',
    'salesman': 'Salesman',
  };
  return map[role] ?? (role.isEmpty ? '—' : role);
}

/// 1275875 → "1,275,875" (paise hon to do decimal).
String _fmtAmt(double v) {
  final text = v.abs().toStringAsFixed(v == v.truncate() ? 0 : 2);
  final parts = text.split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => ',',
  );
  return '${v < 0 ? '-' : ''}$whole${parts.length > 1 ? '.${parts[1]}' : ''}';
}

String _rs(double v) => 'Rs. ${_fmtAmt(v)}';

InputDecoration _searchDecor(String hint) => InputDecoration(
  hintText: hint,
  hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF8A8FA3)),
  prefixIcon: const TextFieldIcon(
    AppIcons.search,
    size: 18,
    color: Color(0xFF8A8FA3),
  ),
  filled: true,
  fillColor: Colors.white,
  contentPadding: const EdgeInsets.symmetric(vertical: 12),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: Color(0xFFE7E9F0)),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: Color(0xFFE7E9F0)),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: _primary, width: 1.5),
  ),
);

// ── Employee detail panel (right slider / bottom sheet) ─────────────────────

class _EmployeeDetailPanel extends ConsumerWidget {
  final EmployeeSalaryModel employee;
  final DateTime from;
  final DateTime to;
  const _EmployeeDetailPanel({
    super.key,
    required this.employee,
    required this.from,
    required this.to,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = employee;
    final detailAsync = ref.watch(
      employeeDetailProvider((
        userId: e.userId,
        employeeSalaryId: e.id,
        branchId: e.branchId,
        from: from,
        to: to,
      )),
    );
    final d = detailAsync.value;
    String f(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    final month = '${f(from)} - ${f(to)}';

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: const Color(0xFFEAEFFD),
                child: Text(
                  e.userName.isNotEmpty ? e.userName[0].toUpperCase() : '?',
                  style: const TextStyle(
                    color: _primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.userName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _RoleBadge(role: _roleLabel(e.userRole)),
                  ],
                ),
              ),
              const SizedBox(width: 28),
            ],
          ),
          const SizedBox(height: 20),
          _section('Contact'),
          _row('Email', d == null ? '…' : (d.email.isEmpty ? '—' : d.email)),
          _row('Phone', d == null ? '…' : (d.phone.isEmpty ? '—' : d.phone)),
          _row('Branch', e.branchName.isEmpty ? '—' : e.branchName),
          _row(
            'Status',
            d == null ? '…' : (d.isActive ? 'Active' : 'Inactive'),
          ),
          const SizedBox(height: 16),
          _section('Salary'),
          _row('Base Salary', 'Rs. ${_fmtAmt(e.salary)}'),
          _row('Commission %', '${_fmtAmt(e.commissionPercent)}%'),
          _row('Total Sale', 'Rs. ${_fmtAmt(e.totalSales)}'),
          _row('Sale Return', 'Rs. ${_fmtAmt(e.totalSalesReturn)}'),
          _row('Net Sale', 'Rs. ${_fmtAmt(e.netSale)}'),
          _row('Commission Amount', 'Rs. ${_fmtAmt(e.commissionAmount)}'),
          _row(
            'Net Salary',
            'Rs. ${_fmtAmt(e.netSalary)}',
            bold: true,
            color: _primary,
          ),
          const SizedBox(height: 16),
          _section('Activity ($month)'),
          if (detailAsync.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: AppLoading(),
            )
          else if (detailAsync.hasError)
            Text(
              friendlyError(detailAsync.error),
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            )
          else if (d != null) ...[
            _row('Pairs Sold', '${d.pairs}', bold: true),
            _row('Invoices', '${d.invoices}'),
            _row('Sale Amount', 'Rs. ${_fmtAmt(d.saleAmount)}'),
            _row('Commission Earned', 'Rs. ${_fmtAmt(d.commissionEarned)}'),
          ],
        ],
      ),
    );
  }

  Widget _section(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      t.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: Color(0xFF8A8FA3),
      ),
    ),
  );

  Widget _row(String label, String value, {bool bold = false, Color? color}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 13, color: Color(0xFF8A8FA3)),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  color: color ?? const Color(0xFF2D2D3A),
                ),
              ),
            ),
          ],
        ),
      );
}
