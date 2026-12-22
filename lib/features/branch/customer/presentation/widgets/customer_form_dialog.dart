import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/model/customer_model.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';

class CustomerFormDialog extends StatefulWidget {
  final CustomerModel? customer;
  final String branchId;
  final ValueChanged<CustomerModel> onSave;

  const CustomerFormDialog({
    super.key,
    this.customer,
    required this.branchId,
    required this.onSave,
  });

  @override
  State<CustomerFormDialog> createState() => _CustomerFormDialogState();
}

class _CustomerFormDialogState extends State<CustomerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _balanceCtrl;

  @override
  void initState() {
    super.initState();
    final c = widget.customer;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _emailCtrl = TextEditingController(text: c?.email ?? '');
    _addressCtrl = TextEditingController(text: c?.address ?? '');
    _phoneCtrl = TextEditingController(text: c?.phoneNumber ?? '');
    _balanceCtrl = TextEditingController(
      text: (c?.openingBalance != null && c!.openingBalance != 0)
          ? c.openingBalance.toString()
          : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.customer != null;
    return AlertDialog(
      title: Row(
        children: [
          const AppIcon(
            AppIcons.personOutline,
            color: AppColors.lightPrimary,
            size: 20,
          ),
          const SizedBox(width: 8),
          Text(
            isEdit ? 'Edit Customer' : 'Add Customer',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
          ),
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
                  label: 'Name *',
                  hint: 'Customer full name',
                  icon: AppIcons.personOutline,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Name is required'
                      : null,
                ),
                const SizedBox(height: 14),
                _Field(
                  controller: _phoneCtrl,
                  label: 'Phone Number',
                  hint: '0300-0000000',
                  icon: AppIcons.phoneOutlined,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 14),
                _Field(
                  controller: _emailCtrl,
                  label: 'Email',
                  hint: 'customer@example.com',
                  icon: AppIcons.emailOutlined,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    if (v != null && v.trim().isNotEmpty) {
                      final emailRegex = RegExp(r'^[\w\.\-]+@[\w\-]+\.\w+$');
                      if (!emailRegex.hasMatch(v.trim())) {
                        return 'Enter a valid email';
                      }
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _Field(
                  controller: _addressCtrl,
                  label: 'Address',
                  hint: 'Street, City',
                  icon: AppIcons.locationOnOutlined,
                  maxLines: 2,
                ),
                const SizedBox(height: 14),
                _Field(
                  controller: _balanceCtrl,
                  label: 'Opening Balance',
                  hint: '0.00',
                  icon: AppIcons.accountBalanceWalletOutlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
                  ],
                  validator: (v) {
                    if (v != null && v.isNotEmpty) {
                      if (double.tryParse(v) == null)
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
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.lightPrimary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              widget.onSave(
                CustomerModel(
                  id: widget.customer?.id ?? '',
                  branchId: widget.branchId,
                  name: _nameCtrl.text.trim(),
                  email: _emailCtrl.text.trim(),
                  address: _addressCtrl.text.trim(),
                  phoneNumber: _phoneCtrl.text.trim(),
                  openingBalance:
                      double.tryParse(_balanceCtrl.text.trim()) ?? 0,
                  loyaltyPoints: widget.customer?.loyaltyPoints ?? 0,
                ),
              );
              Navigator.pop(context);
            }
          },
          child: Text(isEdit ? 'Update' : 'Save'),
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
  final int maxLines;

  const _Field({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.validator,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      cursorHeight: 16,
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(fontSize: 13),
        prefixIcon: TextFieldIcon(
          icon,
          size: 18,
          color: const Color(0xFF8A8FA3),
        ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE7E9F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE7E9F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: AppColors.lightPrimary,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.redAccent),
        ),
      ),
    );
  }
}
