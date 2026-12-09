import 'package:safishoe_app/core/widget/app_dropdown_style.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import '../../data/model/head_office_model.dart';

class HeadOfficeFormDialog extends StatefulWidget {
  final HeadOfficeModel? headOffice;
  final ValueChanged<HeadOfficeModel> onSave;

  const HeadOfficeFormDialog({super.key, this.headOffice, required this.onSave});

  @override
  State<HeadOfficeFormDialog> createState() => _HeadOfficeFormDialogState();
}

class _HeadOfficeFormDialogState extends State<HeadOfficeFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _city;
  String _status = 'active';

  @override
  void initState() {
    super.initState();
    final h = widget.headOffice;
    _name = TextEditingController(text: h?.headOfficeName ?? '');
    _address = TextEditingController(text: h?.address ?? '');
    _phone = TextEditingController(text: h?.phoneNumber ?? '');
    _city = TextEditingController(text: h?.city ?? '');
    _status = h?.status ?? 'active';
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.headOffice != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit Head Office' : 'Add Head Office',
          style: const TextStyle(fontWeight: FontWeight.w600)),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(controller: _name, label: 'Head Office Name *', required: true),
              const SizedBox(height: 12),
              _field(controller: _address, label: 'Address'),
              const SizedBox(height: 12),
              _field(controller: _city, label: 'City'),
              const SizedBox(height: 12),
              _field(
                  controller: _phone,
                  label: 'Phone Number',
                  keyboardType: TextInputType.phone),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                icon: appDropdownIcon,
                borderRadius: BorderRadius.circular(10),
                focusColor: Colors.transparent,
                initialValue: _status,
                decoration: _decor('Status'),
                items: const [
                  DropdownMenuItem(value: 'active', child: Text('Active')),
                  DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                ],
                onChanged: (v) => setState(() => _status = v ?? 'active'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.lightPrimary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              widget.onSave(HeadOfficeModel(
                id: widget.headOffice?.id ?? '',
                headOfficeName: _name.text.trim(),
                address: _address.text.trim(),
                phoneNumber: _phone.text.trim(),
                city: _city.text.trim(),
                status: _status,
              ));
              Navigator.pop(context);
            }
          },
          child: Text(isEdit ? 'Update' : 'Save'),
        ),
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    bool required = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(cursorHeight: 16, 
      controller: controller,
      keyboardType: keyboardType,
      decoration: _decor(label),
      validator: required
          ? (v) => (v == null || v.trim().isEmpty) ? '$label is required' : null
          : null,
    );
  }

  InputDecoration _decor(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 13),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFE7E9F0))),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFE7E9F0))),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.lightPrimary, width: 1.5)),
      );
}
