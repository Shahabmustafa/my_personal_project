import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:safishoe_app/core/pagination/load_more_list_view.dart';
import 'package:safishoe_app/core/utils/date_format.dart' as dfmt;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/bank_entry_model.dart';
import '../providers/bank_providers.dart';
import '../widgets/bank_entry_card.dart';
import '../widgets/bank_entry_form_dialog.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/error_view.dart' as shared;
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';
class BankEntriesScreen extends ConsumerStatefulWidget {
  const BankEntriesScreen({super.key});

  @override
  ConsumerState<BankEntriesScreen> createState() => _BankEntriesScreenState();
}

class _BankEntriesScreenState extends ConsumerState<BankEntriesScreen> {
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.invalidate(bankEntriesProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(bankEntriesProvider);
    final isMobile     = MediaQuery.of(context).size.width < 768;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: entriesAsync.when(
        loading: () => const AppLoading(),
        error: (e, _) => _ErrorView(
          message: friendlyError(e),
          onRetry: () => ref.invalidate(bankEntriesProvider),
        ),
        data: (entries) {
          final filtered = entries.where((e) {
            final q = _searchQuery.toLowerCase();
            return e.bankName.toLowerCase().contains(q)      ||
                   e.branchName.toLowerCase().contains(q)    ||
                   e.branchAddress.toLowerCase().contains(q) ||
                   e.accountNumber.toLowerCase().contains(q);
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
                        const Text('Bank Entries',
                            style: TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold)),
                        Text('${entries.length} total entries',
                            style: const TextStyle(
                                fontSize: 13, color: Color(0xFF8A8FA3))),
                      ],
                    ),
                    const Spacer(),
                RefreshIconButton(onRefresh: () => ref.invalidate(bankEntriesProvider)),
                const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () => _showAddDialog(context),
                      icon: const AppIcon(AppIcons.add, size: 18, color: Colors.white),
                      label: const Text('Add Entry'),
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

              // ── Search ──────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: TextField(cursorHeight: 16, 
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration:
                      _searchDecor('Search by bank, branch, account...'),
                ),
              ),

              // ── Content ─────────────────────────────────────────────────
              Expanded(
                child: filtered.isEmpty
                    ? const _EmptyView()
                    : isMobile
                        ? _MobileList(
                            entries: filtered,
                            onDelete: (e) => _confirmDelete(context, e),
                          )
                        : _DesktopTable(
                            entries: filtered,
                            onDelete: (e) => _confirmDelete(context, e),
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
      builder: (_) => BankEntryFormDialog(
        onSave: ({
          required bankId,
          required branchIds,
          required accountNumber,
          required openingBalance,
        }) async {
          try {
            for (var i = 0; i < branchIds.length; i++) {
              await ref.read(bankRepositoryProvider).addBankEntry(
                    bankId:         bankId,
                    branchId:       branchIds[i],
                    accountNumber:  accountNumber,
                    openingBalance: i == 0 ? openingBalance : 0,
                  );
            }
            ref.invalidate(bankEntriesProvider);
            if (context.mounted) {
              _snack(context, 'Bank entry added successfully!', Colors.green);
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

  void _confirmDelete(BuildContext context, BankEntryModel entry) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Entry?'),
        content: Text(
            'Delete the entry for "${entry.bankName}" – ${entry.branchName}?'),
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
                    .read(bankRepositoryProvider)
                    .removeBankEntry(entry.id);
                ref.invalidate(bankEntriesProvider);
                if (context.mounted) {
                  _snack(context, 'Entry deleted successfully!', Colors.orange);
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

  void _snack(BuildContext ctx, String msg, Color color) {
    color == Colors.red ? AppToast.error(msg) : AppToast.success(msg);
  }
}

// ── Desktop Table ─────────────────────────────────────────────────────────────

class _DesktopTable extends StatelessWidget {
  final List<BankEntryModel> entries;
  final Function(BankEntryModel) onDelete;

  const _DesktopTable({required this.entries, required this.onDelete});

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
          child: Column(
            children: [
              // Header row
              Container(
                decoration: const BoxDecoration(
                  color: AppColors.lightPrimary,
                  border: Border(
                      bottom: BorderSide(color: Color(0xFFE7E9F0))),
                ),
                child: Row(children: [
                  _TH('#',               flex: 1),
                  _TH('Bank',            flex: 3),
                  _TH('Branch',          flex: 3),
                  _TH('Address',         flex: 4),
                  _TH('Account No.',     flex: 3),
                  _TH('Opening Balance', flex: 3),
                  _TH('Date',            flex: 2),
                  _TH('Action',          flex: 2),
                ]),
              ),
              // Data rows
              Expanded(
                child: LoadMoreListView(
                  itemCount: entries.length,
                  itemBuilder: (_, i) {
                    final e      = entries[i];
                    final isLast = i == entries.length - 1;
                    return Container(
                      decoration: BoxDecoration(
                        color: i.isEven
                            ? Colors.white
                            : const Color(0xFFF7F8FC),
                        border: isLast
                            ? null
                            : const Border(
                                bottom: BorderSide(
                                    color: Color(0xFFE7E9F0))),
                      ),
                      child: Row(children: [
                        // #
                        Expanded(
                          flex: 1,
                          child: _TD(
                            child: Text('${i + 1}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF8A8FA3))),
                          ),
                        ),
                        // Bank
                        Expanded(
                          flex: 3,
                          child: _TD(
                            child: Row(children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEAEFFD),
                                  borderRadius:
                                      BorderRadius.circular(6),
                                ),
                                child: const AppIcon(
                                    AppIcons.accountBalanceOutlined,
                                    size: 15,
                                    color: AppColors.lightPrimary),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  e.bankName.isEmpty ? '—' : e.bankName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ]),
                          ),
                        ),
                        // Branch name
                        Expanded(
                          flex: 3,
                          child: _TD(
                            child: Row(children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEAF5E6),
                                  borderRadius:
                                      BorderRadius.circular(6),
                                ),
                                child: const AppIcon(
                                    AppIcons.storeOutlined,
                                    size: 15,
                                    color: Color(0xFF2E7D32)),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  e.branchName.isEmpty
                                      ? '—'
                                      : e.branchName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ]),
                          ),
                        ),
                        // Address + city
                        Expanded(
                          flex: 4,
                          child: _TD(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (e.branchAddress.isNotEmpty)
                                  _MiniRow(
                                      icon: AppIcons.locationOnOutlined,
                                      text: e.branchAddress),
                                if (e.branchCity.isNotEmpty)
                                  _MiniRow(
                                      icon: AppIcons.locationCityOutlined,
                                      text: e.branchCity),
                                if (e.branchAddress.isEmpty &&
                                    e.branchCity.isEmpty)
                                  const Text('—',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF8A8FA3))),
                              ],
                            ),
                          ),
                        ),
                        // Account number
                        Expanded(
                          flex: 3,
                          child: _TD(
                            child: Text(
                              e.accountNumber.isEmpty
                                  ? '—'
                                  : e.accountNumber,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF2D2D3A)),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        // Opening balance
                        Expanded(
                          flex: 3,
                          child: _TD(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAEFFD),
                                borderRadius:
                                    BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Rs. ${e.openingBalance.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  color: AppColors.lightPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Date
                        Expanded(
                          flex: 2,
                          child: _TD(
                            child: Text(
                              _fmt(e.createdAt),
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF8A8FA3)),
                            ),
                          ),
                        ),
                        // Delete
                        Expanded(
                          flex: 2,
                          child: _TD(
                            child: _IconBtn(
                              icon: AppIcons.deleteOutline,
                              color: Colors.redAccent,
                              tooltip: 'Delete',
                              onTap: () => onDelete(e),
                            ),
                          ),
                        ),
                      ]),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _fmt(DateTime dt) => dfmt.fmtDateTime(dt);
}

// ── Mobile List ───────────────────────────────────────────────────────────────

class _MobileList extends StatelessWidget {
  final List<BankEntryModel> entries;
  final Function(BankEntryModel) onDelete;

  const _MobileList({required this.entries, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return LoadMoreListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: entries.length,
      itemBuilder: (_, i) => BankEntryCard(
        entry: entries[i],
        onDelete: () => onDelete(entries[i]),
      ),
    );
  }
}

// ── Shared Widgets ────────────────────────────────────────────────────────────

class _TH extends StatelessWidget {
  final String text;
  final int flex;
  const _TH(this.text, {this.flex = 1});

  @override
  Widget build(BuildContext context) => Expanded(
        flex: flex,
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(text,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  letterSpacing: 0.3)),
        ),
      );
}

class _TD extends StatelessWidget {
  final Widget child;
  const _TD({required this.child});

  @override
  Widget build(BuildContext context) => Padding(
      padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: child);
}

class _MiniRow extends StatelessWidget {
  final String icon;
  final String text;
  const _MiniRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(children: [
        AppIcon(icon, size: 11, color: const Color(0xFF8A8FA3)),
        const SizedBox(width: 4),
        Expanded(
          child: Text(text,
              style: const TextStyle(
                  fontSize: 12, color: Color(0xFF8A8FA3)),
              overflow: TextOverflow.ellipsis),
        ),
      ]);
}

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
          AppIcon(AppIcons.accountBalanceOutlined,
              size: 48, color: Colors.grey[300]),
          const SizedBox(height: 12),
          const Text('No entries found',
              style: TextStyle(color: Color(0xFF8A8FA3))),
        ]),
      );
}

InputDecoration _searchDecor(String hint) => InputDecoration(
      hintText: hint,
      hintStyle:
          const TextStyle(fontSize: 13, color: Color(0xFF8A8FA3)),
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
