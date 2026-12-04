import 'package:flutter/material.dart';

import 'package:safishoe_app/core/color/app_color.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import '../../data/datasource/b1g1_offer_datasource.dart';

const _muted = Color(0xFF8A8FA3);
const _line = Color(0xFFE7E9F0);

/// Ek article (color / brand / category / type ke sath) aur us ke sizes.
class _ArticleGroup {
  final List<B1g1Variant> variants;
  _ArticleGroup(this.variants);

  B1g1Variant get first => variants.first;

  String get name => first.productName;

  /// Size ke baghair details.
  String get details => [
        first.colorName,
        first.brandName,
        first.categoryName,
        first.typeName,
      ].where((s) => s.isNotEmpty).join(' • ');

  bool get samePrice => variants.every((v) => v.salePrice == first.salePrice);

  String get priceLabel {
    final prices = variants.map((v) => v.salePrice).toList()..sort();
    final low = 'Rs ${prices.first.toStringAsFixed(0)}';
    return samePrice ? low : '$low – ${prices.last.toStringAsFixed(0)}';
  }
}

String _sizeLabel(B1g1Variant v) =>
    v.sizeName.isEmpty ? 'No size' : 'Size ${v.sizeName}';

/// Variants ko size chhor kar group karta hai; sizes number ke hisaab se.
List<_ArticleGroup> _group(Iterable<B1g1Variant> variants) {
  final map = <String, List<B1g1Variant>>{};
  for (final v in variants) {
    // key = product|size|color|brand|category|type
    final parts = v.key.split('|')..removeAt(1);
    map.putIfAbsent(parts.join('|'), () => []).add(v);
  }
  for (final list in map.values) {
    list.sort((a, b) {
      final x = num.tryParse(a.sizeName), y = num.tryParse(b.sizeName);
      return x != null && y != null
          ? x.compareTo(y)
          : a.sizeName.compareTo(b.sizeName);
    });
  }
  return [for (final list in map.values) _ArticleGroup(list)];
}

/// "Articles" field — chune hue articles ek ek row mein (sizes ke sath),
/// neeche picker kholne ka button.
class B1g1ArticleField extends StatelessWidget {
  final List<B1g1Variant> all;

  /// Selected branches se bahar wale variants ke naam dikhane ke liye.
  final List<B1g1Variant> known;
  final Set<String> selected;
  final bool loading;
  final ValueChanged<Set<String>> onChanged;

  const B1g1ArticleField({
    super.key,
    required this.all,
    this.known = const [],
    required this.selected,
    this.loading = false,
    required this.onChanged,
  });

  Future<void> _pick(BuildContext context) async {
    final res = await showDialog<Set<String>>(
      context: context,
      builder: (_) => _ArticlePickerDialog(all: all, selected: selected),
    );
    if (res != null) onChanged(res);
  }

  @override
  Widget build(BuildContext context) {
    final byKey = {for (final v in [...known, ...all]) v.key: v};
    final groups = _group([
      for (final k in selected)
        if (byKey[k] != null) byKey[k]!,
    ]);
    final unknown = {
      for (final k in selected)
        if (byKey[k] == null) k,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selected.isNotEmpty) ...[
          Container(
            constraints: const BoxConstraints(maxHeight: 180),
            decoration: BoxDecoration(
              border: Border.all(color: _line),
              borderRadius: BorderRadius.circular(10),
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final g in groups)
                  _SelectedRow(
                    title: g.name,
                    subtitle: [
                      if (g.details.isNotEmpty) g.details,
                      g.variants.map(_sizeLabel).join(', '),
                    ].join('  ·  '),
                    onRemove: () => onChanged(
                        {...selected}..removeAll(g.variants.map((v) => v.key))),
                  ),
                if (unknown.isNotEmpty)
                  _SelectedRow(
                    title: '${unknown.length} other article(s)',
                    subtitle: 'Not in the current stock list',
                    onRemove: () =>
                        onChanged({...selected}..removeAll(unknown)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: loading ? null : () => _pick(context),
          icon: loading
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const AppIcon(AppIcons.add,
                  size: 16, color: AppColors.lightPrimary),
          label: Text(loading
              ? 'Loading articles...'
              : selected.isEmpty
                  ? 'Select Articles'
                  : 'Add / Edit Articles'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            side: const BorderSide(color: AppColors.lightBorder),
          ),
        ),
      ],
    );
  }
}

class _SelectedRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onRemove;

  const _SelectedRow({
    required this.title,
    required this.subtitle,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
              Text(subtitle,
                  style: const TextStyle(fontSize: 11, color: _muted)),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Remove',
          visualDensity: VisualDensity.compact,
          icon: const AppIcon(AppIcons.close, size: 14, color: _muted),
          onPressed: onRemove,
        ),
      ]),
    );
  }
}

class _ArticlePickerDialog extends StatefulWidget {
  final List<B1g1Variant> all;
  final Set<String> selected;
  const _ArticlePickerDialog({required this.all, required this.selected});

  @override
  State<_ArticlePickerDialog> createState() => _ArticlePickerDialogState();
}

class _ArticlePickerDialogState extends State<_ArticlePickerDialog> {
  late final Set<String> _selected = {...widget.selected};
  String _search = '';

  /// Article, color, size, brand, category, type ya barcode — kisi se bhi.
  List<B1g1Variant> get _filtered {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return widget.all;
    return widget.all
        .where((v) => '${v.label} ${v.barcode}'.toLowerCase().contains(q))
        .toList();
  }

  void _set(Iterable<B1g1Variant> variants, bool on) => setState(() {
        for (final v in variants) {
          on ? _selected.add(v.key) : _selected.remove(v.key);
        }
      });

  /// true = sab chune hue, false = koi nahi, null = kuch.
  bool? _state(List<B1g1Variant> variants) {
    final n = variants.where((v) => _selected.contains(v.key)).length;
    if (n == 0) return false;
    return n == variants.length ? true : null;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final groups = _group(filtered);
    final allState = _state(filtered);

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 680),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 10, 12),
              child: Row(children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Select Articles',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('${_selected.length} size(s) selected',
                          style:
                              const TextStyle(fontSize: 12, color: _muted)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const AppIcon(AppIcons.close, size: 16),
                  onPressed: () => Navigator.pop(context),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                cursorHeight: 16,
                autofocus: true,
                onChanged: (v) => setState(() => _search = v),
                decoration: const InputDecoration(
                  hintText: 'Search article, color, size, brand, barcode...',
                  prefixIcon: TextFieldIcon(AppIcons.search, size: 18),
                  isDense: true,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
              child: Row(children: [
                Checkbox(
                  tristate: true,
                  value: allState,
                  onChanged: filtered.isEmpty
                      ? null
                      : (_) => _set(filtered, allState != true),
                ),
                Text(
                    'Select all  (${groups.length} articles, ${filtered.length} sizes)',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600)),
                const Spacer(),
                if (_selected.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(_selected.clear),
                    child: const Text('Clear all'),
                  ),
              ]),
            ),
            const Divider(height: 1),
            Expanded(
              child: ColoredBox(
                color: AppColors.lightBackground,
                child: groups.isEmpty
                    ? const Center(
                        child: Text('No articles found',
                            style: TextStyle(color: _muted)))
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: groups.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _groupCard(groups[i]),
                      ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, _selected),
                    child: Text('Done (${_selected.length})'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupCard(_ArticleGroup g) {
    final state = _state(g.variants);
    final active = state != false;

    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: active ? AppColors.lightPrimary : _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => _set(g.variants, state != true),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 14, 4),
              child: Row(children: [
                Checkbox(
                  tristate: true,
                  value: state,
                  onChanged: (_) => _set(g.variants, state != true),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.name,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                      if (g.details.isNotEmpty)
                        Text(g.details,
                            style:
                                const TextStyle(fontSize: 11, color: _muted)),
                    ],
                  ),
                ),
                Text(g.priceLabel,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(52, 2, 14, 12),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final v in g.variants)
                  _sizeChip(v, showPrice: !g.samePrice),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sizeChip(B1g1Variant v, {required bool showPrice}) {
    final on = _selected.contains(v.key);
    return FilterChip(
      label: Text(showPrice
          ? '${_sizeLabel(v)} · Rs ${v.salePrice.toStringAsFixed(0)}'
          : _sizeLabel(v)),
      tooltip: v.barcode.isEmpty ? null : 'Barcode: ${v.barcode}',
      selected: on,
      showCheckmark: false,
      selectedColor: AppColors.lightPrimary,
      backgroundColor: Colors.white,
      side: BorderSide(
          color: on ? AppColors.lightPrimary : AppColors.lightBorder),
      labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: on ? Colors.white : AppColors.lightText),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onSelected: (s) => _set([v], s),
    );
  }
}
