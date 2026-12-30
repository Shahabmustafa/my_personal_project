import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/error_view.dart' as shared;
import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/assign_filter_dialog.dart';
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';
import 'package:safishoe_app/features/branch/shared/current_branch_provider.dart';
import '../../data/models/bank_entry_model.dart';
import '../providers/bank_providers.dart';
import '../widgets/bank_transactions_panel.dart';

/// Bank accounts ki list + selected account ki saari transactions.
/// Head office: sab accounts. Branch (`restrictToOwnBranch`): sirf apni branch ke.
class BankStatementScreen extends ConsumerStatefulWidget {
  final bool restrictToOwnBranch;
  const BankStatementScreen({super.key, this.restrictToOwnBranch = false});

  @override
  ConsumerState<BankStatementScreen> createState() =>
      _BankStatementScreenState();
}

class _BankStatementScreenState extends ConsumerState<BankStatementScreen> {
  String? _selectedId;

  /// Null = All branches. Default: sirf aaj ki transactions.
  String? _branchFilter;
  DateTime? _from = _today();
  DateTime? _to = _today();

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  int get _activeFilterCount =>
      (_branchFilter != null ? 1 : 0) +
      (_from != null ? 1 : 0) +
      (_to != null ? 1 : 0);

  Future<void> _openFilter(List<BankEntryModel> all) async {
    final branches = <String, String>{};
    for (final e in all) {
      branches[e.branchId] = e.branchName;
    }
    final r = await showAssignFilterDialog(
      context,
      branchLabel: 'Branch',
      allLabel: 'All Branches',
      branches: branches,
      showBranch: !widget.restrictToOwnBranch,
      current: (branch: _branchFilter, branch2: null, from: _from, to: _to),
    );
    if (r == null || !mounted) return;
    setState(() {
      _branchFilter = r.branch;
      _from = r.from;
      _to = r.to;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.invalidate(bankEntriesProvider);
    });
  }

  void _refresh() {
    ref.invalidate(bankEntriesProvider);
    if (_selectedId != null) {
      ref.invalidate(bankTransactionsProvider(_selectedId!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bankEntriesProvider);
    final isMobile = MediaQuery.of(context).size.width < 900;
    final branchId = widget.restrictToOwnBranch
        ? ref.watch(currentBranchIdProvider)
        : null;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: async.when(
        loading: () => const AppLoading(),
        error: (e, _) => shared.ErrorView(
          error: friendlyError(e),
          onRetry: () => ref.invalidate(bankEntriesProvider),
        ),
        data: (all) {
          final scoped = branchId == null
              ? all
              : all.where((e) => e.branchId == branchId).toList();
          final entries = _branchFilter == null
              ? scoped
              : scoped.where((e) => e.branchId == _branchFilter).toList();
          BankEntryModel? selected;
          for (final e in entries) {
            if (e.id == _selectedId) selected = e;
          }
          if (selected == null && !isMobile && entries.isNotEmpty) {
            selected = entries.first;
          }

          final list = _AccountList(
            entries: entries,
            selectedId: selected?.id,
            onSelect: (e) {
              if (isMobile) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      backgroundColor: const Color(0xFFF7F8FC),
                      appBar: AppBar(
                        title: Text('${e.bankName} – ${e.branchName}'),
                        backgroundColor: Colors.white,
                        surfaceTintColor: Colors.white,
                      ),
                      body: Padding(
                        padding: const EdgeInsets.all(16),
                        child: BankTransactionsPanel(
                          entry: e,
                          from: _from,
                          to: _to,
                        ),
                      ),
                    ),
                  ),
                );
              } else {
                setState(() => _selectedId = e.id);
              }
            },
          );

          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bank Statement',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${entries.length} bank accounts',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF8A8FA3),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Badge(
                        isLabelVisible: _activeFilterCount > 0,
                        label: Text('$_activeFilterCount'),
                        child: OutlinedButton.icon(
                          onPressed: () => _openFilter(scoped),
                          icon: const AppIcon(
                            AppIcons.filterAltOutlined,
                            size: 18,
                          ),
                          label: const Text('Filter'),
                        ),
                      ),
                    ),
                    RefreshIconButton(onRefresh: _refresh),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: entries.isEmpty
                      ? const Center(
                          child: Text(
                            'No bank accounts found',
                            style: TextStyle(color: Color(0xFF8A8FA3)),
                          ),
                        )
                      : isMobile
                      ? list
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(width: 340, child: list),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(
                                    color: const Color(0xFFE7E9F0),
                                  ),
                                ),
                                child: selected == null
                                    ? const SizedBox()
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${selected.bankName} – ${selected.branchName}',
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            selected.accountNumber.isEmpty
                                                ? 'No account number'
                                                : 'Account: ${selected.accountNumber}',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: Color(0xFF8A8FA3),
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          Expanded(
                                            child: BankTransactionsPanel(
                                              key: ValueKey(selected.id),
                                              entry: selected,
                                              from: _from,
                                              to: _to,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AccountList extends StatelessWidget {
  final List<BankEntryModel> entries;
  final String? selectedId;
  final ValueChanged<BankEntryModel> onSelect;
  const _AccountList({
    required this.entries,
    required this.selectedId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: entries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final e = entries[i];
        final sel = e.id == selectedId;
        return InkWell(
          onTap: () => onSelect(e),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: sel ? const Color(0xFFEAEFFD) : Colors.white,
              border: Border.all(
                color: sel ? AppColors.lightPrimary : const Color(0xFFE7E9F0),
                width: sel ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.branchName.isEmpty ? '—' : e.branchName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  e.bankName,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF2D2D3A),
                  ),
                ),
                Text(
                  e.accountNumber.isEmpty ? '—' : e.accountNumber,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8A8FA3),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Balance: Rs. ${e.openingBalance.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightPrimary,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
