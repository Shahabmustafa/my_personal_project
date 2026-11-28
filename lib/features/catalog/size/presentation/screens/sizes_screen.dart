import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/model/size_model.dart';
import '../providers/size_provider.dart';
import '../providers/size_state.dart';
import '../widgets/size_form_dialog.dart';
import '../widgets/size_groups_dialog.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';
class SizesScreen extends ConsumerStatefulWidget {
  final bool readOnly;
  /// Size Groups (for the Add Stock size grid) are superadmin-only.
  final bool showSizeGroups;
  const SizesScreen(
      {super.key, this.readOnly = false, this.showSizeGroups = false});

  @override
  ConsumerState<SizesScreen> createState() => _SizesScreenState();
}

class _SizesScreenState extends ConsumerState<SizesScreen> {
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(sizeProvider.notifier).loadAll();
    });
  }

  void _showForm({SizeModel? item}) {
    showDialog(
      context: context,
      builder: (_) => SizeFormDialog(
        item: item,
        onSave: (m) => item == null
            ? ref.read(sizeProvider.notifier).create(m)
            : ref.read(sizeProvider.notifier).update(m),
      ),
    );
  }

  void _confirmDelete(SizeModel item) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Size'),
        content: Text('Delete "${item.number}"?'),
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
            onPressed: () {
              ref.read(sizeProvider.notifier).delete(item.id);
              Navigator.pop(context);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sizeProvider);

    ref.listen<SizeState>(sizeProvider, (_, next) {
      if (next.status == SizeStatus.error && next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(next.errorMessage!),
          behavior: SnackBarBehavior.floating,));
      }
    });

    final filtered = state.items
        .where((c) => c.number.toLowerCase().contains(_search.toLowerCase()))
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Sizes',
                        style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                    Text('${state.items.length} total sizes',
                        style: const TextStyle(
                            fontSize: 13, color: Color(0xFF8A8FA3))),
                  ],
                ),
                const Spacer(),
                RefreshIconButton(onRefresh: () => ref.read(sizeProvider.notifier).loadAll()),
                const SizedBox(width: 8),
                if (widget.showSizeGroups) ...[
                  OutlinedButton.icon(
                    onPressed: () => showDialog(
                      context: context,
                      builder: (_) =>
                          SizeGroupsDialog(readOnly: widget.readOnly),
                    ),
                    icon: const AppIcon(AppIcons.formatSizeOutlined,
                        size: 18, color: AppColors.lightPrimary),
                    label: const Text('Size Groups'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.lightPrimary,
                      side: const BorderSide(color: AppColors.lightPrimary),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                ElevatedButton.icon(
                  onPressed: () => _showForm(),
                  icon: const AppIcon(AppIcons.add, size: 18, color: Colors.white),
                  label: const Text('Add Size'),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: TextField(cursorHeight: 16, 
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search sizes...',
                hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF8A8FA3)),
                prefixIcon: const TextFieldIcon(AppIcons.search, size: 18, color: Color(0xFF8A8FA3)),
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
                    borderSide: const BorderSide(
                        color: AppColors.lightPrimary, width: 1.5)),
              ),
            ),
          ),
          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                // A failed add/edit/delete only shows the snackbar; keep the list.
                : state.status == SizeStatus.error && state.items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AppIcon(AppIcons.errorOutline,
                                size: 48, color: Colors.redAccent),
                            const SizedBox(height: 12),
                            Text(state.errorMessage ?? 'Error',
                                style: const TextStyle(
                                    color: Color(0xFF8A8FA3))),
                            const SizedBox(height: 16),
                            ElevatedButton(
                                onPressed: () => ref
                                    .read(sizeProvider.notifier)
                                    .loadAll(),
                                child: const Text('Retry')),
                          ],
                        ),
                      )
                    : filtered.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(AppIcons.formatSizeOutlined,
                                    size: 48, color: Colors.grey[300]),
                                const SizedBox(height: 12),
                                Text(
                                  _search.isEmpty
                                      ? 'No sizes found'
                                      : 'No results for "$_search"',
                                  style: const TextStyle(
                                      color: Color(0xFF8A8FA3)),
                                ),
                              ],
                            ),
                          )
                        : _TableView(
                            items: filtered,
                            fieldLabel: 'Size Number',
                            readOnly: widget.readOnly,
                            onEdit: _showForm,
                            onDelete: _confirmDelete,
                          ),
          ),
        ],
      ),
    );
  }
}

class _TableView extends StatelessWidget {
  final List<SizeModel> items;
  final String fieldLabel;
  final bool readOnly;
  final Function({SizeModel? item}) onEdit;
  final Function(SizeModel) onDelete;

  const _TableView({
    required this.items,
    required this.fieldLabel,
    this.readOnly = false,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E9F0)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Column(
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: AppColors.lightPrimary,
                  border: Border(
                      bottom: BorderSide(color: Color(0xFFE7E9F0))),
                ),
                child: Row(children: [
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      child: Text(fieldLabel,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              letterSpacing: 0.3)),
                    ),
                  ),
                  if (!readOnly)
                    const SizedBox(
                      width: 100,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        child: Text('Actions',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                letterSpacing: 0.3)),
                      ),
                    ),
                ]),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, color: Color(0xFFE7E9F0)),
                  itemBuilder: (_, i) {
                    final item = items[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      child: Row(children: [
                        Expanded(
                          flex: 4,
                          child: Text(item.number,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                  color: Color(0xFF1A1D2E))),
                        ),
                        if (!readOnly)
                          SizedBox(
                            width: 100,
                            child: Row(children: [
                              _IconBtn(
                                icon: AppIcons.editOutlined,
                                color: AppColors.lightPrimary,
                                tooltip: 'Edit',
                                onTap: () => onEdit(item: item),
                              ),
                              const SizedBox(width: 8),
                              _IconBtn(
                                icon: AppIcons.deleteOutline,
                                color: Colors.redAccent,
                                tooltip: 'Delete',
                                onTap: () => onDelete(item),
                              ),
                            ]),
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
  Widget build(BuildContext context) {
    return Tooltip(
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
}
