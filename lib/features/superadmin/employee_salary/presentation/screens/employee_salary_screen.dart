import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:safishoe_app/core/utils/date_format.dart' as dfmt;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/employee_salary_model.dart';
import '../providers/employee_salary_providers.dart';
import '../widgets/employee_salary_card.dart';
import '../widgets/employee_salary_form_dialog.dart';
import '../widgets/employee_salary_history_dialog.dart';
import '../widgets/employee_salary_edit_dialog.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/error_view.dart' as shared;
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';
import 'package:safishoe_app/core/widget/dash_charts.dart' show fullNum;
class EmployeeSalaryScreen extends ConsumerStatefulWidget {
  const EmployeeSalaryScreen({super.key});

  @override
  ConsumerState<EmployeeSalaryScreen> createState() =>
      _EmployeeSalaryScreenState();
}

class _EmployeeSalaryScreenState extends ConsumerState<EmployeeSalaryScreen> {
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.invalidate(employeeSalariesProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final salariesAsync = ref.watch(employeeSalariesProvider);
    final isMobile       = MediaQuery.of(context).size.width < 768;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: salariesAsync.when(
        loading: () => const AppLoading(),
        error: (e, _) => _ErrorView(
          message: friendlyError(e),
          onRetry: () => ref.invalidate(employeeSalariesProvider),
        ),
        data: (salaries) {
          final filtered = salaries.where((s) {
            final q = _searchQuery.toLowerCase();
            return s.userName.toLowerCase().contains(q) ||
                s.branchName.toLowerCase().contains(q);
          }).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Employee Salary',
                            style: TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold)),
                        Text('${salaries.length} total records',
                            style: const TextStyle(
                                fontSize: 13, color: Color(0xFF8A8FA3))),
                      ],
                    ),
                    const Spacer(),
                RefreshIconButton(onRefresh: () => ref.invalidate(employeeSalariesProvider)),
                const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () => _showAddDialog(context),
                      icon: const AppIcon(AppIcons.add, size: 18, color: Colors.white),
                      label: const Text('Add Salary'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.lightPrimary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Summary ─────────────────────────────────────────────────
              if (!isMobile)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: _SalaryStats(salaries: filtered),
                ),

              // ── Search ──────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: TextField(cursorHeight: 16, 
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: _searchDecor('Search by employee, branch...'),
                ),
              ),

              // ── Content ─────────────────────────────────────────────────
              Expanded(
                child: filtered.isEmpty
                    ? const _EmptyView()
                    : isMobile
                        ? _MobileList(
                            salaries: filtered,
                            onDelete: (s) => _confirmDelete(context, s),
                            onHistory: (s) => _showHistory(context, s),
                            onEdit: (s) => _showEdit(context, s),
                          )
                        : _DesktopTable(
                            salaries: filtered,
                            onDelete: (s) => _confirmDelete(context, s),
                            onHistory: (s) => _showHistory(context, s),
                            onEdit: (s) => _showEdit(context, s),
                          ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ── Add Dialog ─────────────────────────────────────────────────────────────

  void _showAddDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => EmployeeSalaryFormDialog(
        onSave: ({
          required userId,
          required branchId,
          required salary,
          required commissionPercent,
          required totalSales,
          required totalSalesReturn,
        }) async {
          try {
            await ref.read(employeeSalaryRepositoryProvider).addEmployeeSalary(
                  userId:            userId,
                  branchId:          branchId,
                  salary:            salary,
                  commissionPercent: commissionPercent,
                  totalSales:        totalSales,
                  totalSalesReturn:  totalSalesReturn,
                );
            ref.invalidate(employeeSalariesProvider);
            if (context.mounted) {
              _snack(context, 'Salary added successfully!', Colors.green);
            }
          } catch (e) {
            if (context.mounted) {
              _snack(context, friendlyError(e, prefix: 'Error: '), Colors.red);
            }
          }
        },
      ),
    );
  }

  // ── Confirm Delete ─────────────────────────────────────────────────────────

  void _confirmDelete(BuildContext context, EmployeeSalaryModel salary) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Salary Record?'),
        content: Text(
            'Delete the salary record of "${salary.displayName}" – ${salary.branchName}?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(context);
              try {
                await ref
                    .read(employeeSalaryRepositoryProvider)
                    .removeEmployeeSalary(salary.id);
                ref.invalidate(employeeSalariesProvider);
                if (context.mounted) {
                  _snack(context, 'Record deleted successfully!', Colors.orange);
                }
              } catch (e) {
                if (context.mounted) {
                  _snack(context, friendlyError(e, prefix: 'Error: '), Colors.red);
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // ── Edit Dialog (salary + commission) ─────────────────────────────────────

  void _showEdit(BuildContext context, EmployeeSalaryModel salary) {
    showDialog(
      context: context,
      builder: (_) => EmployeeSalaryEditDialog(
        salary: salary,
        onSave: ({required double salary_, required double commissionPercent}) async {
          try {
            await ref.read(employeeSalaryRepositoryProvider).updateEmployeeSalary(
                  id: salary.id,
                  salary: salary_,
                  commissionPercent: commissionPercent,
                );
            ref.invalidate(employeeSalariesProvider);
            if (context.mounted) {
              _snack(context, 'Salary updated successfully!', Colors.green);
            }
          } catch (e) {
            if (context.mounted) {
              _snack(context, friendlyError(e, prefix: 'Error: '), Colors.red);
            }
          }
        },
      ),
    );
  }

  // ── History Dialog ─────────────────────────────────────────────────────────

  void _showHistory(BuildContext context, EmployeeSalaryModel salary) {
    showDialog(
      context: context,
      builder: (_) => EmployeeSalaryHistoryDialog(salary: salary),
    );
  }

  void _snack(BuildContext ctx, String msg, Color color) {
    color == Colors.red ? AppToast.error(msg) : AppToast.success(msg);
  }
}

// ── Summary cards ─────────────────────────────────────────────────────────────

class _SalaryStats extends StatelessWidget {
  final List<EmployeeSalaryModel> salaries;
  const _SalaryStats({required this.salaries});

  @override
  Widget build(BuildContext context) {
    final totalSalary = salaries.fold<double>(0, (t, s) => t + s.salary);
    final totalNet = salaries.fold<double>(0, (t, s) => t + s.netSalary);
    final cards = [
      _StatCard('Employees', '${salaries.length}', AppColors.lightPrimary),
      _StatCard('Total Base Salary', 'Rs. ${fullNum(totalSalary)}',
          const Color(0xFF1A1D23)),
      _StatCard('Total Net Salary', 'Rs. ${fullNum(totalNet)}',
          const Color(0xFF22A06B)),
    ];
    return Row(children: [
      for (var i = 0; i < cards.length; i++) ...[
        if (i > 0) const SizedBox(width: 14),
        Expanded(child: cards[i]),
      ],
    ]);
  }
}

class _StatCard extends StatelessWidget {
  final String label, value;
  final Color color;
  const _StatCard(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE7E9F0)),
        ),
        child: Row(children: [
          Container(
            width: 4,
            height: 34,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF8A8FA3))),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value,
                      style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: color)),
                ),
              ],
            ),
          ),
        ]),
      );
}

// ── Desktop Table ─────────────────────────────────────────────────────────────

// (label, flex, right-aligned, fixed width — null = flex)
const _cols = <(String, int, bool, double?)>[
  ('#', 1, false, 56),
  ('Employee', 4, false, null),
  ('Role', 2, false, 124),
  ('Branch', 3, false, null),
  ('Salary', 3, true, null),
  ('Commission', 3, true, null),
  ('Net Sale', 3, true, null),
  ('Net Salary', 3, true, null),
  ('Date', 3, false, 176),
  ('Action', 3, false, 150),
];

class _DesktopTable extends StatelessWidget {
  final List<EmployeeSalaryModel> salaries;
  final Function(EmployeeSalaryModel) onDelete;
  final Function(EmployeeSalaryModel) onHistory;
  final Function(EmployeeSalaryModel) onEdit;

  const _DesktopTable(
      {required this.salaries,
      required this.onDelete,
      required this.onHistory,
      required this.onEdit});

  static const _line = Color(0xFFE7E9F0);
  static const _muted = Color(0xFF8A8FA3);

  Widget _cell(int col, Widget child) {
    final fixed = _cols[col].$4;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Align(
        alignment:
            _cols[col].$3 ? Alignment.centerRight : Alignment.centerLeft,
        child: child,
      ),
    );
    return fixed != null
        ? SizedBox(width: fixed, child: content)
        : Expanded(flex: _cols[col].$2, child: content);
  }

  Widget _pill(String text, Color fg, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(text,
            maxLines: 1,
            softWrap: false,
            style:
                TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
      );

  Widget _money(double v, {bool bold = false}) => Text(
        'Rs. ${fullNum(v)}',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
            fontSize: 13,
            fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
            color: const Color(0xFF1A1D23)),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _line),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: LayoutBuilder(builder: (context, c) {
            const minWidth = 1240.0;
            final width = c.maxWidth < minWidth ? minWidth : c.maxWidth;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: width,
                child: Column(
                  children: [
                    Container(
                      color: AppColors.lightPrimary,
                      child: Row(children: [
                        for (var i = 0; i < _cols.length; i++)
                          _cell(
                            i,
                            Text(_cols[i].$1,
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    letterSpacing: 0.3)),
                          ),
                      ]),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: salaries.length,
                        itemBuilder: (_, i) => _row(salaries[i], i),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _row(EmployeeSalaryModel s, int i) {
    final name = s.displayName.isEmpty ? '—' : s.displayName;
    final role = s.userRole.isEmpty
        ? '—'
        : '${s.userRole[0].toUpperCase()}${s.userRole.substring(1)}';
    return Container(
      decoration: BoxDecoration(
        color: i.isEven ? Colors.white : const Color(0xFFFAFBFE),
        border: const Border(bottom: BorderSide(color: _line)),
      ),
      child: Row(children: [
        _cell(
            0,
            Text('${i + 1}',
                style: const TextStyle(fontSize: 13, color: _muted))),
        _cell(
          1,
          Row(children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: AppColors.lightPrimary.withValues(alpha: 0.12),
              child: Text(name[0].toUpperCase(),
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.lightPrimary)),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13)),
            ),
          ]),
        ),
        _cell(
            2,
            _pill(
                role,
                s.userRole.toLowerCase() == 'manager'
                    ? const Color(0xFF6C47E8)
                    : const Color(0xFF8A5A00),
                s.userRole.toLowerCase() == 'manager'
                    ? const Color(0xFFEFEAFD)
                    : const Color(0xFFFFF3DC))),
        _cell(
            3,
            Text(s.branchName.isEmpty ? '—' : s.branchName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Color(0xFF4B5062)))),
        _cell(4, _money(s.salary)),
        _cell(
            5,
            Text('${s.commissionPercent.toStringAsFixed(1)}%',
                style: const TextStyle(fontSize: 13))),
        _cell(6, _money(s.netSale)),
        _cell(
            7,
            _pill('Rs. ${fullNum(s.netSalary)}', const Color(0xFF1B7F55),
                const Color(0xFFE6F6EE))),
        _cell(
            8,
            Text(dfmt.fmtDateTime(s.createdAt),
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(fontSize: 12, color: _muted))),
        _cell(
          9,
          Row(mainAxisSize: MainAxisSize.min, children: [
            _IconBtn(
              icon: AppIcons.editOutlined,
              color: AppColors.lightPrimary,
              tooltip: 'Edit salary & commission',
              onTap: () => onEdit(s),
            ),
            const SizedBox(width: 6),
            _IconBtn(
              icon: AppIcons.history,
              color: AppColors.lightPrimary,
              tooltip: 'History',
              onTap: () => onHistory(s),
            ),
            const SizedBox(width: 6),
            _IconBtn(
              icon: AppIcons.deleteOutline,
              color: Colors.redAccent,
              tooltip: 'Delete',
              onTap: () => onDelete(s),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ── Mobile List ───────────────────────────────────────────────────────────────

class _MobileList extends StatelessWidget {
  final List<EmployeeSalaryModel> salaries;
  final Function(EmployeeSalaryModel) onDelete;
  final Function(EmployeeSalaryModel) onHistory;
  final Function(EmployeeSalaryModel) onEdit;

  const _MobileList(
      {required this.salaries,
      required this.onDelete,
      required this.onHistory,
      required this.onEdit});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: salaries.length,
      itemBuilder: (_, i) => EmployeeSalaryCard(
        salary: salaries[i],
        onDelete: () => onDelete(salaries[i]),
        onHistory: () => onHistory(salaries[i]),
        onEdit: () => onEdit(salaries[i]),
      ),
    );
  }
}

// ── Shared Widgets ────────────────────────────────────────────────────────────

class _IconBtn extends StatelessWidget {
  final String icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;
  const _IconBtn(
      {required this.icon,
      required this.color,
      required this.tooltip,
      required this.onTap});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(6)),
            child: AppIcon(icon, size: 16, color: color),
          ),
        ),
      );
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
  Widget build(BuildContext context) => Center(
        child:
            Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          AppIcon(AppIcons.paymentsOutlined, size: 48, color: Colors.grey[300]),
          const SizedBox(height: 12),
          const Text('No salary records found',
              style: TextStyle(color: Color(0xFF8A8FA3))),
        ]),
      );
}

InputDecoration _searchDecor(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF8A8FA3)),
      prefixIcon: const TextFieldIcon(AppIcons.search, size: 24, color: Color(0xFF8A8FA3)),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE7E9F0))),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE7E9F0))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide:
              const BorderSide(color: AppColors.lightPrimary, width: 1.5)),
    );
