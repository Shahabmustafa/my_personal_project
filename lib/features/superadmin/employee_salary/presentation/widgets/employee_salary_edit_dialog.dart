import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:safishoe_app/core/color/app_color.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import '../../data/models/employee_salary_model.dart';

/// Employee ki salary aur commission % badalne ka dialog. Employee aur branch
/// sirf dikhte hain (branch Users screen se assign hoti hai).
class EmployeeSalaryEditDialog extends StatefulWidget {
  final EmployeeSalaryModel salary;
  final Future<void> Function({
    required double salary_,
    required double commissionPercent,
  }) onSave;

  const EmployeeSalaryEditDialog({
    super.key,
    required this.salary,
    required this.onSave,
  });

  @override
  State<EmployeeSalaryEditDialog> createState() =>
      _EmployeeSalaryEditDialogState();
}

class _EmployeeSalaryEditDialogState extends State<EmployeeSalaryEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _salaryCtrl = TextEditingController(
      text: widget.salary.salary.toStringAsFixed(
          widget.salary.salary == widget.salary.salary.roundToDouble() ? 0 : 2));
  late final _commissionCtrl = TextEditingController(
      text: widget.salary.commissionPercent.toString());
  bool _saving = false;

  @override
  void dispose() {
    _salaryCtrl.dispose();
    _commissionCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await widget.onSave(
      salary_: double.parse(_salaryCtrl.text.trim()),
      commissionPercent: double.parse(_commissionCtrl.text.trim()),
    );
    if (mounted) Navigator.pop(context);
  }

  InputDecoration _decor(String label, String icon) => InputDecoration(
        labelText: label,
        prefixIcon: TextFieldIcon(icon, size: 24, color: const Color(0xFF8A8FA3)),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      );

  String? _validate(String? v, {double? max}) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null || n < 0) return 'Enter a valid number';
    if (max != null && n > max) return 'Cannot exceed $max';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.salary;
    final role = s.userRole.isEmpty
        ? ''
        : '${s.userRole[0].toUpperCase()}${s.userRole.substring(1)}';
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Edit Salary', style: TextStyle(fontWeight: FontWeight.w600)),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.userName,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              Text('${role.isEmpty ? '' : '$role · '}${s.branchName}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF8A8FA3))),
              const SizedBox(height: 16),
              TextFormField(
                controller: _salaryCtrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$'))],
                decoration: _decor('Salary', AppIcons.currencyRupeeOutlined),
                validator: _validate,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _commissionCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$'))],
                decoration: _decor('Commission %', AppIcons.percentOutlined),
                validator: (v) => _validate(v, max: 100),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.lightPrimary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Save'),
        ),
      ],
    );
  }
}
