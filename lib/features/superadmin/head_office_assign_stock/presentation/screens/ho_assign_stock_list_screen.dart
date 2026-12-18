import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:safishoe_app/core/utils/date_format.dart' as dfmt;
import 'package:safishoe_app/core/pagination/client_pager.dart';
import 'package:safishoe_app/core/widget/assign_filter_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../report/presentation/widgets/report_detail_panel.dart';
import '../../../report/presentation/widgets/report_summary_card.dart';
import '../../../report/presentation/widgets/report_table_shell.dart';
import '../../data/models/ho_assign_stock_model.dart';
import '../providers/ho_assign_stock_provider.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import 'package:safishoe_app/core/service/print/print_service.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/core/widget/error_view.dart' as shared;
/// Stock assignment history. Lays the data out the same way as the sale
/// reports: summary cards, a scrollable [ReportTableShell] table, a right
/// slide-in detail panel on "View", and a pagination bar.
///
/// [byBranch] false → "Assign Stock by Admin" (head office → branch).
/// [byBranch] true  → "Assign Stock by Branch" (branch → branch transfers);
/// dono mein sirf View/Print — accept/reject receiving branch khud karti hai.
class HoAssignStockListScreen extends ConsumerStatefulWidget {
  final bool byBranch;
  const HoAssignStockListScreen({super.key, this.byBranch = false});

  @override
  ConsumerState<HoAssignStockListScreen> createState() =>
      _HoAssignStockListScreenState();
}

class _HoAssignStockListScreenState
    extends ConsumerState<HoAssignStockListScreen> {
  static const _accent = AppColors.lightPrimary;

  List<StatusFilterOption> _statusOptions = const [];
  String _filterStatus = 'all';
  String? _filterTo; // receiving branch id
  String? _filterFrom; // sending branch name (branch-to-branch only)
  DateTime? _startDate;
  DateTime? _endDate;
  late final _pager = ClientPager(onChange: () { if (mounted) setState(() {}); });
  HoAssignStockModel? _selected;

  StateNotifierProvider<HoAssignListNotifier, HoAssignListState>
      get _listProvider =>
          widget.byBranch ? hoBranchAssignListProvider : hoAssignListProvider;

  String get _title =>
      widget.byBranch ? 'Assign Stock by Branch' : 'Assign Stock by Admin';

  String _senderOf(HoAssignStockModel a) =>
      a.assignedByName ?? (widget.byBranch ? '—' : 'Head Office');

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(
        () => ref.read(_listProvider.notifier).loadAssignments());
  }

  bool get _hasDateFilter => _startDate != null || _endDate != null;

  List<HoAssignStockModel> _applyFilters(List<HoAssignStockModel> all) {
    DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
    final from = _startDate == null ? null : dayOf(_startDate!);
    final to = _endDate == null ? null : dayOf(_endDate!);
    return all.where((a) {
      if (_filterStatus != 'all' && a.status != _filterStatus) return false;
      if (_filterTo != null && a.branchId != _filterTo) return false;
      if (_filterFrom != null && a.assignedByName != _filterFrom) return false;
      final d = dayOf(a.assignedAt);
      if (from != null && d.isBefore(from)) return false;
      if (to != null && d.isAfter(to)) return false;
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final listState = ref.watch(_listProvider);
    final notifier = ref.read(_listProvider.notifier);

    final toOptions = <String, String>{};
    final fromOptions = <String, String>{};
    for (final a in listState.assignments) {
      toOptions[a.branchId] = a.branchName ?? a.branchId;
      final by = a.assignedByName;
      if (by != null && by.isNotEmpty) fromOptions[by] = by;
    }

    final filtered = _applyFilters(listState.assignments);
    final totalCount = filtered.length;
    final pageRows = _pager.take(filtered);

    final totalPairs = filtered.fold<int>(0, (s, a) => s + a.totalPairs);
    final totalValue = filtered.fold<double>(0, (s, a) => s + a.totalValue);
    final totalSaleValue =
        filtered.fold<double>(0, (s, a) => s + a.totalSaleValue);
    final pendingCount =
        filtered.where((a) => a.status == 'pending').length;
    final isMobile = Responsive(context).isMobile;

    final titleRow = Row(
      children: [
        const AppIcon(AppIcons.history, color: _accent, size: 24),
        const SizedBox(width: 8),
        Expanded(
          child: Text(_title,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.bold)),
        ),
      ],
    );

    final headerActions = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (_hasDateFilter)
          TextButton.icon(
            onPressed: () => setState(() {
              _startDate = null;
              _endDate = null;
              _pager.reset();
            }),
            icon: const AppIcon(AppIcons.clear, size: 16),
            label: Text(_rangeLabel(_startDate, _endDate)),
          ),
        OutlinedButton.icon(
          icon: const AppIcon(AppIcons.filterAltOutlined, size: 18),
          label: const Text('Filter'),
          onPressed: () async {
            final byBranch = widget.byBranch;
            final r = await showAssignFilterDialog(
              context,
              branchLabel: byBranch ? 'Assigned By' : 'Assigned To',
              allLabel: 'All branches',
              branches: byBranch ? fromOptions : toOptions,
              branch2Label: byBranch ? 'Assigned To' : null,
              branch2AllLabel: 'All branches',
              branches2: byBranch ? toOptions : null,
              current: (
                branch: byBranch ? _filterFrom : _filterTo,
                branch2: byBranch ? _filterTo : null,
                from: _startDate,
                to: _endDate,
              ),
      statusOptions: _statusOptions,
      status: _filterStatus,
      onStatus: (v) => _filterStatus = v,
    );
            if (r == null) return;
            setState(() {
              if (byBranch) {
                _filterFrom = r.branch;
                _filterTo = r.branch2;
              } else {
                _filterTo = r.branch;
              }
              _startDate = r.from;
              _endDate = r.to;
              _pager.reset();
              _selected = null;
            });
          },
        ),
        IconButton(
          icon: const AppIcon(AppIcons.refresh, size: 18),
          tooltip: 'Refresh',
          onPressed: notifier.loadAssignments,
        ),
      ],
    );

    final summaryCards = [
      ReportSummaryCard(
        label: 'Total Assignments',
        value: '$totalCount',
        icon: AppIcons.assignmentOutlined,
        color: _accent,
      ),
      ReportSummaryCard(
        label: 'Pairs Assigned',
        value: '$totalPairs',
        icon: AppIcons.inventory2Outlined,
        color: const Color(0xFF6A1B9A),
      ),
      ReportSummaryCard(
        label: 'Total Purchase Value',
        value: 'Rs. ${_money(totalValue)}',
        icon: AppIcons.accountBalanceWalletOutlined,
        color: const Color(0xFF22A06B),
      ),
      ReportSummaryCard(
        label: 'Total Sale Value',
        value: 'Rs. ${_money(totalSaleValue)}',
        icon: AppIcons.sellOutlined,
        color: const Color(0xFF6C4DE0),
      ),
      ReportSummaryCard(
        label: 'Pending',
        value: '$pendingCount',
        icon: AppIcons.hourglassEmptyOutlined,
        color: const Color(0xFFE56A00),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleRow,
                    const SizedBox(height: 8),
                    headerActions,
                  ],
                )
              : Row(
                  children: [
                    const AppIcon(AppIcons.history, color: _accent, size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_title,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                    ),
                    headerActions,
                  ],
                ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (ctx, c) {
              final w = c.maxWidth;
              final cols = w > 800 ? summaryCards.length : w > 560 ? 2 : 1;
              const gap = 14.0;
              final cardW = (w - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final card in summaryCards)
                    SizedBox(width: cardW, child: card),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Builder(builder: (_) {
            _statusOptions = buildStatusOptions(listState.assignments, (x) => x.status);
            return const SizedBox.shrink();
          }),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: listState.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : listState.error != null
                          ? _ErrorView(
                              message: listState.error!,
                              onRetry: notifier.loadAssignments,
                            )
                          : pageRows.isEmpty
                              ? Center(
                                  child: Text(
                                    _filterStatus == 'all' &&
                                            !_hasDateFilter &&
                                            _filterTo == null &&
                                            _filterFrom == null
                                        ? 'No assignments yet'
                                        : 'No assignments match this filter',
                                    style: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: 15),
                                  ),
                                )
                              : ReportTableShell(
 onLoadMore: () => _pager.loadMore(filtered.length),
 isLoadingMore: _pager.isLoading,
                                  columns: const [
                                    DataColumn(label: Text('Assignment No')),
                                    DataColumn(label: Text('Assigned By')),
                                    DataColumn(label: Text('Assigned To')),
                                    DataColumn(
                                        label: Text('Pairs'), numeric: true),
                                    DataColumn(
                                        label: Text('Purchase Value'),
                                        numeric: true),
                                    DataColumn(
                                        label: Text('Sale Value'),
                                        numeric: true),
                                    DataColumn(label: Text('Date')),
                                    DataColumn(label: Text('Status')),
                                    DataColumn(label: Text('Actions')),
                                  ],
                                  rows: [
                                    for (final a in pageRows)
                                      DataRow(
                                        selected: _selected?.id == a.id,
                                        cells: [
                                          DataCell(Text(a.assignmentNumber,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontFamily: 'monospace',
                                                  color: _accent))),
                                          DataCell(Text(
                                              _senderOf(a))),
                                          DataCell(Text(
                                              a.branchName ?? a.branchId)),
                                          DataCell(Text('${a.totalPairs}')),
                                          DataCell(Text(
                                              a.totalValue.toStringAsFixed(0))),
                                          DataCell(Text(
                                              a.totalSaleValue.toStringAsFixed(0))),
                                          DataCell(
                                              Text(_fmtDateTime(a.assignedAt))),
                                          DataCell(_StatusChip(a.status)),
                                          DataCell(_rowActions(a)),
                                        ],
                                      ),
                                  ],
                                ),
                ),
                if (_selected != null)
                  ReportDetailOverlay(
                    title: _selected!.assignmentNumber,
                    subtitle:
                        '${_selected!.branchName ?? '—'} · ${_fmtDateTime(_selected!.assignedAt)}',
                    accent: _accent,
                    onClose: () => setState(() => _selected = null),
                    child: _AssignmentDetailBody(assignmentId: _selected!.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowActions(HoAssignStockModel a) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const AppIcon(AppIcons.visibilityOutlined, size: 19),
          tooltip: 'View',
          onPressed: () => setState(() => _selected = a),
        ),
        IconButton(
          icon: const AppIcon(AppIcons.printOutlined, size: 19),
          tooltip: 'Print slip',
          onPressed: () => _onPrint(a),
        ),
      ],
    );
  }

  Future<void> _onPrint(HoAssignStockModel a) async {
    try {
      // The list rows only carry totals — load the items for the slip.
      final detail =
          await ref.read(hoAssignmentDetailProvider(a.id).future);
      await ThermalPrintService.printStockSlip(
        title: 'STOCK ASSIGNMENT',
        documentNumberLabel: 'Assignment #',
        documentNumber: a.assignmentNumber,
        date: a.assignedAt,
        fromName: _senderOf(a),
        toName: a.branchName ?? '-',
        lines: detail.items
            .map((i) => StockSlipLine(
                  name: i.productName ?? '-',
                  sizeName: i.sizeName,
                  colorName: i.colorName,
                  quantity: i.quantity,
                ))
            .toList(),
        footerNote: switch (a.status) {
          'accepted' => 'Accepted by the receiving branch.',
          'rejected' => 'Rejected by the receiving branch.',
          _ => 'Stock stays pending until the receiving branch accepts it.',
        },
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.error(friendlyError(e, prefix: 'Print failed: '));
    }
  }

  

  String _rangeLabel(DateTime? start, DateTime? end) {
    final s = start == null ? '…' : dfmt.fmtDateOnly(start);
    final e = end == null ? '…' : dfmt.fmtDateOnly(end);
    return '$s – $e';
  }
}

// ── Detail panel body ─────────────────────────────────────────────────────

class _AssignmentDetailBody extends ConsumerWidget {
  final String assignmentId;
  const _AssignmentDetailBody({required this.assignmentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(hoAssignmentDetailProvider(assignmentId));
    return detail.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (e, _) =>
          ErrorView(error: e, onRetry: () => ref.invalidate(hoAssignmentDetailProvider)),
      data: (a) {
        final items = a.items;
        final pairs = items.fold<int>(0, (s, it) => s + it.quantity);
        final purchaseVal = items.fold<double>(
            0, (s, it) => s + it.purchasePrice * it.quantity);
        final saleVal = items.fold<double>(
            0, (s, it) => s + it.salePrice * it.quantity);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DetailKV('Assigned By', a.assignedByName ?? '—'),
            DetailKV('Assigned To', a.branchName ?? '—'),
            DetailKV('Assigned', _fmtDateTime(a.assignedAt)),
            DetailKV(
              'Status',
              a.status[0].toUpperCase() + a.status.substring(1),
              valueColor: _statusColor(a.status),
            ),
            if (a.acceptedAt != null)
              DetailKV('Accepted', _fmtDateTime(a.acceptedAt!)),
            if ((a.notes ?? '').isNotEmpty) DetailKV('Notes', a.notes!),
            const DetailDivider(),
            DetailSectionLabel('ITEMS (${items.length})'),
            for (final it in items)
              DetailProductRow(
                name: it.productName ?? 'Item',
                sizeName: it.sizeName,
                colorName: it.colorName,
                quantity: it.quantity,
                total: it.purchasePrice * it.quantity,
                purchasePrice: it.purchasePrice,
                salePrice: it.salePrice,
              ),
            const DetailDivider(),
            DetailKV('Total Pairs', '$pairs'),
            DetailKV('Purchase Value', 'Rs. ${purchaseVal.toStringAsFixed(0)}',
                bold: true, valueColor: const Color(0xFF22A06B)),
            DetailKV('Sale Value', 'Rs. ${saleVal.toStringAsFixed(0)}'),
          ],
        );
      },
    );
  }
}

// ── Small shared bits ─────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  final Object? message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) =>
      shared.ErrorView(error: message, onRetry: onRetry);
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip(this.status);

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    String label;
    String icon;

    switch (status) {
      case 'accepted':
        bg = Colors.green.shade50;
        fg = Colors.green.shade700;
        label = 'Accepted';
        icon = AppIcons.checkCircleOutline;
        break;
      case 'rejected':
        bg = Colors.red.shade50;
        fg = Colors.red.shade700;
        label = 'Rejected';
        icon = AppIcons.cancelOutlined;
        break;
      default:
        bg = Colors.orange.shade50;
        fg = Colors.orange.shade700;
        label = 'Pending';
        icon = AppIcons.hourglassEmptyOutlined;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
        ],
      ),
    );
  }
}

Color _statusColor(String s) {
  switch (s) {
    case 'accepted':
      return Colors.green.shade700;
    case 'rejected':
      return Colors.red.shade700;
    default:
      return Colors.orange.shade700;
  }
}

String _fmtDate(DateTime dt) => dfmt.fmtDateTime(dt);

/// Date plus 12-hour local time, e.g. "05/10/2026 03:42 PM".
String _fmtDateTime(DateTime dt) {
  final l = dt.toLocal();
  final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
  final ampm = l.hour < 12 ? 'AM' : 'PM';
  return '${_fmtDate(l)} ${h.toString().padLeft(2, '0')}:'
      '${l.minute.toString().padLeft(2, '0')} $ampm';
}

/// Whole-rupee amount with thousands separators, e.g. 1875000 -> "1,875,000".
String _money(double v) {
  final s = v.round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i != 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}
