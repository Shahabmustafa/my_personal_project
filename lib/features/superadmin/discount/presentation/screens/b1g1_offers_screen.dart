import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/widget/app_dropdown.dart';
import '../../data/datasource/b1g1_offer_datasource.dart';
import '../../data/model/b1g1_offer_model.dart';
import '../providers/b1g1_offer_provider.dart';
import '../widgets/b1g1_article_picker.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';

/// Admin yahan "Buy 1 Get 1 Free" offers banata hai — kin Articles (size /
/// color ke sath) par lagega. Sab branches ki Sale Invoice mein har 2 pairs mein
/// se sasta wala khud free ho jata hai. Offer wali invoice par koi aur
/// discount nahi lagta aur offer wale items return/exchange nahi hote.
class B1g1OffersScreen extends ConsumerWidget {
  const B1g1OffersScreen({super.key});

  static const _accent = AppColors.lightPrimary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offersAsync = ref.watch(b1g1OffersProvider);
    final products = ref.watch(b1g1ProductsProvider).value ?? const [];
    final variants = ref.watch(b1g1VariantsProvider).value ?? const [];
    final variantByKey = {for (final v in variants) v.key: v};
    final branches = ref.watch(b1g1BranchesProvider).value ?? const [];

    String names(List<String> ids, List<B1g1Lookup> all) {
      final byId = {for (final l in all) l.id: l.name};
      return ids.map((id) => byId[id] ?? '…').join(', ');
    }

    final titleBlock = const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Buy 1 Get 1 Free',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        SizedBox(height: 4),
        Text(
          'On the selected articles, the cheaper of every 2 pairs is free — for the selected branches. Items in this offer cannot be returned.',
          style: TextStyle(fontSize: 13, color: Color(0xFF8A8FA3)),
        ),
      ],
    );

    final addBtn = ElevatedButton.icon(
      onPressed: () => _openForm(context),
      icon: const AppIcon(AppIcons.add, size: 18, color: Colors.white),
      label: const Text('Add Offer'),
      style: ElevatedButton.styleFrom(
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

    final isMobile = MediaQuery.of(context).size.width < 768;

    final refreshBtn = RefreshIconButton(onRefresh: () {
      ref.invalidate(b1g1OffersProvider);
      ref.invalidate(b1g1ProductsProvider);
      ref.invalidate(b1g1VariantsProvider);
      ref.invalidate(b1g1BranchesProvider);
    });

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [Expanded(child: titleBlock), refreshBtn]),
                    const SizedBox(height: 12),
                    SizedBox(width: double.infinity, child: addBtn),
                  ],
                )
              : Row(children: [
                  Expanded(child: titleBlock),
                  refreshBtn,
                  const SizedBox(width: 8),
                  addBtn,
                ]),
          const SizedBox(height: 16),
          Expanded(
            child: offersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: ErrorView(error: e, onRetry: () => ref.invalidate(b1g1OffersProvider)),
              ),
              data: (offers) => offers.isEmpty
                  ? const Center(
                      child: Text('No offers created yet',
                          style: TextStyle(color: Color(0xFF8A8FA3))))
                  : ListView.builder(
                      itemCount: offers.length,
                      itemBuilder: (_, i) {
                        final o = offers[i];
                        return _OfferCard(
                          offer: o,
                          targets: [
                            'Branches: ${o.branchIds.isEmpty ? 'All branches' : names(o.branchIds, branches)}',
                            if (o.variantKeys.isNotEmpty)
                              'Articles: ${o.variantKeys.map((k) => variantByKey[k]?.label ?? '…').join(', ')}',
                            if (o.productIds.isNotEmpty)
                              'Articles (all sizes/colors): ${names(o.productIds, products)}',
                          ],
                          onEdit: () => _openForm(context, offer: o),
                          onDelete: () => _confirmDelete(context, ref, o),
                          onToggle: (v) async {
                            await ref
                                .read(b1g1OfferDatasourceProvider)
                                .setActive(o.id, v);
                            ref.invalidate(b1g1OffersProvider);
                          },
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  void _openForm(BuildContext context, {B1g1OfferModel? offer}) {
    showDialog(
      context: context,
      builder: (_) => _OfferFormDialog(offer: offer),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, B1g1OfferModel o) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Offer?'),
        content: Text('Delete the offer "${o.name}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await ref.read(b1g1OfferDatasourceProvider).delete(o.id);
              ref.invalidate(b1g1OffersProvider);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class _OfferCard extends StatelessWidget {
  final B1g1OfferModel offer;
  final List<String> targets;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggle;

  const _OfferCard({
    required this.offer,
    required this.targets,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final running = offer.isRunningOn(DateTime.now());
    final dates = [
      if (offer.startDate != null) 'From ${_fmtDate(offer.startDate!)}',
      if (offer.endDate != null) 'To ${_fmtDate(offer.endDate!)}',
    ].join('  ·  ');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _OfferBadge(),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(offer.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: running
                          ? const Color(0xFFE6F4EC)
                          : const Color(0xFFF1F2F6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(running ? 'Running' : 'Not running',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: running
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFF8A8FA3))),
                  ),
                ]),
                const SizedBox(height: 6),
                for (final t in targets)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(t,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF5A5F73))),
                  ),
                if (dates.isNotEmpty)
                  Text(dates,
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF8A8FA3))),
              ],
            ),
          ),
          Switch(value: offer.isActive, onChanged: onToggle),
          IconButton(
            icon: const AppIcon(AppIcons.editOutlined, size: 18),
            tooltip: 'Edit',
            onPressed: onEdit,
          ),
          IconButton(
            icon: const AppIcon(AppIcons.deleteOutline,
                size: 18, color: Colors.redAccent),
            tooltip: 'Delete',
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _OfferFormDialog extends ConsumerStatefulWidget {
  final B1g1OfferModel? offer;
  const _OfferFormDialog({this.offer});

  @override
  ConsumerState<_OfferFormDialog> createState() => _OfferFormDialogState();
}

class _OfferFormDialogState extends ConsumerState<_OfferFormDialog> {
  late final TextEditingController _nameCtrl;
  late Set<String> _productIds;
  late Set<String> _variantKeys;
  late Set<String> _branchIds;
  DateTime? _start;
  DateTime? _end;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final o = widget.offer;
    _nameCtrl = TextEditingController(text: o?.name ?? '');
    _productIds = {...?o?.productIds};
    _variantKeys = {...?o?.variantKeys};
    _branchIds = {...?o?.branchIds};
    _start = o?.startDate;
    _end = o?.endDate;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isStart) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isStart ? _start : _end) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    setState(() => isStart ? _start = picked : _end = picked);
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    String? error;
    if (name.isEmpty) {
      error = 'Enter the offer name';
    } else if (_productIds.isEmpty && _variantKeys.isEmpty) {
      error = 'Select at least one article';
    } else if (_start != null && _end != null && _end!.isBefore(_start!)) {
      error = 'End date cannot be before the start date';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(b1g1OfferDatasourceProvider).save(B1g1OfferModel(
            id: widget.offer?.id ?? '',
            name: name,
            productIds: _productIds.toList(),
            variantKeys: _variantKeys.toList(),
            branchIds: _branchIds.toList(),
            startDate: _start,
            endDate: _end,
            isActive: widget.offer?.isActive ?? true,
          ));
      ref.invalidate(b1g1OffersProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  Widget _multi(String label, List<B1g1Lookup> all, Set<String> ids,
      ValueChanged<Set<String>> onChanged) {
    return AppMultiSelectDropdown<B1g1Lookup>(
      label: label,
      allItems: all,
      selectedItems: all.where((l) => ids.contains(l.id)).toList(),
      itemLabel: (l) => l.name,
      onChanged: (list) => setState(() => onChanged(list.map((l) => l.id).toSet())),
    );
  }

  Widget _dateField(String label, DateTime? value, bool isStart) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _pickDate(isStart),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: const TextFieldIcon(AppIcons.calendarTodayOutlined,
                size: 18),
            suffixIcon: value == null
                ? null
                : TextFieldIcon(AppIcons.close,
                    size: 14,
                    onPressed: () => setState(
                        () => isStart ? _start = null : _end = null)),
          ),
          child: Text(
            value == null ? 'Not set' : _fmtDate(value),
            style: TextStyle(
                fontSize: 14,
                color: value == null ? const Color(0xFF8A8FA3) : null),
          ),
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      );

  Widget _hint(String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text,
            style: const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3))),
      );

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(b1g1ProductsProvider).value ?? const [];
    final known = ref.watch(b1g1VariantsProvider).value ?? const [];
    final branchKey = (_branchIds.toList()..sort()).join(',');
    final variantsAsync = ref.watch(b1g1BranchVariantsProvider(branchKey));
    final variants = variantsAsync.value ?? const [];
    final branches = ref.watch(b1g1BranchesProvider).value ?? const [];

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 10, 14),
              child: Row(children: [
                const _OfferBadge(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          widget.offer == null
                              ? 'Add B1G1 Offer'
                              : 'Edit B1G1 Offer',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                      const Text(
                          'Of every two items, the lower priced one is free.',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xFF2E7D32))),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const AppIcon(AppIcons.close, size: 16),
                  onPressed: _saving ? null : () => Navigator.pop(context),
                ),
              ]),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _section('Offer details'),
                    TextField(
                      cursorHeight: 16,
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Offer Name',
                        hintText: 'e.g. Eid Sale',
                      ),
                    ),
                    const SizedBox(height: 12),
                    _multi('Branches', branches, _branchIds,
                        (v) => _branchIds = v),
                    _hint('Leave empty to apply the offer to all branches.'),
                    _section(_variantKeys.isEmpty
                        ? 'Articles'
                        : 'Articles (${_variantKeys.length} sizes selected)'),
                    B1g1ArticleField(
                      all: variants,
                      known: known,
                      selected: _variantKeys,
                      loading: variantsAsync.isLoading,
                      onChanged: (v) => setState(() => _variantKeys = v),
                    ),
                    // Purane offers jin mein poora article (har size/color) chuna tha.
                    if (_productIds.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _multi('Articles (all sizes/colors)', products,
                          _productIds, (v) => _productIds = v),
                    ],
                    _section('Offer period (optional)'),
                    Row(children: [
                      _dateField('Start date', _start, true),
                      const SizedBox(width: 12),
                      _dateField('End date', _end, false),
                    ]),
                    _hint(
                        'Without dates, the offer runs for as long as it is On.'),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(children: [
                Expanded(
                  child: Text(_error ?? '',
                      style: const TextStyle(color: Colors.red, fontSize: 12)),
                ),
                TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Cancel')),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save Offer'),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfferBadge extends StatelessWidget {
  const _OfferBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFE6F4EC),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Text('1+1',
          style: TextStyle(
              fontWeight: FontWeight.w800, color: Color(0xFF2E7D32))),
    );
  }
}
