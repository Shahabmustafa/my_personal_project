import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/utils/error_text.dart';

import '../../data/model/branch_stock_model.dart';
import '../povider/branch_stock_provider.dart';

/// Head office: ek branch ke ek size ka stock edit.
/// Save hone par `true` lautata hai.
class EditBranchStockDialog extends ConsumerStatefulWidget {
  final BranchStockModel item;
  final String branchName;

  const EditBranchStockDialog({
    super.key,
    required this.item,
    required this.branchName,
  });

  @override
  ConsumerState<EditBranchStockDialog> createState() =>
      _EditBranchStockDialogState();
}

class _EditBranchStockDialogState extends ConsumerState<EditBranchStockDialog> {
  final _form = GlobalKey<FormState>();
  late final _qty = TextEditingController(text: '${widget.item.quantity}');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(branchStockRepositoryProvider)
          .updateStock(widget.item, quantity: int.parse(_qty.text));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.item;
    return AlertDialog(
      title: const Text('Edit Stock'),
      content: SizedBox(
        width: 340,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    widget.branchName,
                    i.productName,
                    i.colorName,
                    if (i.sizeName != null) 'Size ${i.sizeName}',
                  ].whereType<String>().join(' · '),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B7280),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _qty,
                  autofocus: true,
                  cursorHeight: 16,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Stock (pairs)'),
                  onFieldSubmitted: (_) => _save(),
                  validator: (v) => int.tryParse(v ?? '') == null
                      ? 'Enter a valid number'
                      : null,
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      _error!,
                      style: const TextStyle(fontSize: 12, color: Colors.red),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
