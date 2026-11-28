import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/model/product_model.dart';
import '../providers/product_provider.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
class ProductFormDialog extends ConsumerStatefulWidget {
  final ProductModel? product;
  final VoidCallback? onSaved;

  const ProductFormDialog({
    super.key,
    this.product,
    this.onSaved,
  });

  @override
  ConsumerState<ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends ConsumerState<ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _salePriceCtrl;
  late final TextEditingController _purchasePriceCtrl;

  bool _isLoading = false;

  /// Server-side "article already exists" message, shown inline under the
  /// Article Name field. Cleared as soon as the name is edited.
  String? _duplicateNameError;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameCtrl = TextEditingController(text: p?.articleName ?? '');
    _salePriceCtrl = TextEditingController(
        text: (p != null && p.salePrice != 0)
            ? p.salePrice.toStringAsFixed(2)
            : '');
    _purchasePriceCtrl = TextEditingController(
        text: (p != null && p.purchasePrice != 0)
            ? p.purchasePrice.toStringAsFixed(2)
            : '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _salePriceCtrl.dispose();
    _purchasePriceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);

    // Check for a duplicate article name up front.
    final duplicate = await ref.read(productProvider.notifier).articleNameExists(
          _nameCtrl.text.trim(),
          excludeId: widget.product?.id,
        );
    if (!mounted) return;
    if (duplicate) {
      setState(() {
        _isLoading = false;
        _duplicateNameError = widget.product == null
            ? 'A product with this article already exists'
            : 'Another product with this article already exists';
      });
      _formKey.currentState?.validate();
      return;
    }

    final model = ProductModel(
      id: widget.product?.id ?? '',
      articleName: _nameCtrl.text.trim(),
      salePrice: double.tryParse(_salePriceCtrl.text.trim()) ?? 0,
      purchasePrice: double.tryParse(_purchasePriceCtrl.text.trim()) ?? 0,
      // Products ab text-only hain; purani image_url (agar ho) jyun ki tyun.
      imageUrl: widget.product?.imageUrl ?? '',
    );

    final error = widget.product == null
        ? await ref.read(productProvider.notifier).create(model)
        : await ref.read(productProvider.notifier).update(model);

    if (!mounted) return;
    if (error != null) {
      final isDuplicate = error.toLowerCase().contains('already exists');
      setState(() {
        _isLoading = false;
        if (isDuplicate) _duplicateNameError = error;
      });
      if (isDuplicate) {
        _formKey.currentState?.validate();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error),
          behavior: SnackBarBehavior.floating,));
      }
      return;
    }
    Navigator.pop(context);
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.product != null;
    return AlertDialog(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const AppIcon(AppIcons.inventory2Outlined,
              color: AppColors.lightPrimary, size: 20),
          const SizedBox(width: 8),
          Text(isEdit ? 'Edit Product' : 'Add Product',
              style: const TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 17)),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 4),
                _Field(
                  controller: _nameCtrl,
                  label: 'Article Name *',
                  hint: 'e.g. Sports Shoe 001',
                  icon: AppIcons.inventory2Outlined,
                  onChanged: (_) {
                    if (_duplicateNameError != null) {
                      setState(() => _duplicateNameError = null);
                    }
                  },
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Article name is required';
                    }
                    if (_duplicateNameError != null) return _duplicateNameError;
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _Field(
                  controller: _salePriceCtrl,
                  label: 'Sale Price *',
                  hint: '0.00',
                  icon: AppIcons.sellOutlined,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
                  ],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Sale price is required';
                    }
                    if (double.tryParse(v.trim()) == null) {
                      return 'Enter a valid amount';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _Field(
                  controller: _purchasePriceCtrl,
                  label: 'Purchase Price *',
                  hint: '0.00',
                  icon: AppIcons.shoppingCartOutlined,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
                  ],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Purchase price is required';
                    }
                    if (double.tryParse(v.trim()) == null) {
                      return 'Enter a valid amount';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.lightPrimary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)),
            padding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: _isLoading ? null : _submit,
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : Text(isEdit ? 'Update' : 'Save'),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final String icon;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;

  const _Field({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.validator,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(cursorHeight: 16, 
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      onChanged: onChanged,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(fontSize: 13),
        prefixIcon: TextFieldIcon(icon, size: 18, color: const Color(0xFF8A8FA3)),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFE7E9F0))),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFE7E9F0))),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide:
                const BorderSide(color: AppColors.lightPrimary, width: 1.5)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Colors.redAccent)),
      ),
    );
  }
}
