import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/keyboard_dropdown.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../branch/presentation/providers/branch_provider.dart';
import '../../data/models/bank_head_model.dart';
import '../providers/bank_providers.dart';

import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
class BankEntryFormDialog extends ConsumerStatefulWidget {
  final void Function({
    required String bankId,
    required List<String> branchIds,
    required String accountNumber,
    required double openingBalance,
  }) onSave;

  const BankEntryFormDialog({super.key, required this.onSave});

  @override
  ConsumerState<BankEntryFormDialog> createState() =>
      _BankEntryFormDialogState();
}

class _BankEntryFormDialogState extends ConsumerState<BankEntryFormDialog> {
  final _formKey     = GlobalKey<FormState>();
  final _accountCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();

  String? _selectedBankId;
  final Set<String> _selectedBranchIds = {};
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(branchProvider.notifier).loadAllBranches();
    });
  }

  @override
  void dispose() {
    _accountCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banksAsync = ref.watch(bankHeadsProvider);

    return AlertDialog(
      title: const Text('Add Bank Entry',
          style: TextStyle(fontWeight: FontWeight.w600)),
      content: SizedBox(
        width: 420,
        child: banksAsync.when(
          loading: () => const SizedBox(
            height: 100,
            child: AppLoading(),
          ),
          error: (e, _) => Text(friendlyError(e, prefix: 'Failed to load banks: '),
              style: const TextStyle(color: Colors.red)),
          data: (banks) {
            if (_selectedBankId == null && banks.isNotEmpty) {
              _selectedBankId = banks.first.id;
            }
            return Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Bank
                  _buildBankDropdown(banks),
                  const SizedBox(height: 12),

                  // Branch
                  _buildBranchDropdown(),
                  const SizedBox(height: 12),

                  // Account Number
                  _buildField(
                    controller: _accountCtrl,
                    label: 'Account Number *',
                    icon: AppIcons.numbersOutlined,
                    required: true,
                  ),
                  const SizedBox(height: 12),

                  // Opening Balance
                  _buildField(
                    controller: _balanceCtrl,
                    label: 'Opening Balance *',
                    icon: AppIcons.currencyRupeeOutlined,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
                    ],
                    required: true,
                    isNumeric: true,
                  ),
                ],
              ),
            );
          },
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
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }

  void _submit() {
    setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedBankId == null || _selectedBranchIds.isEmpty) return;
    widget.onSave(
      bankId:         _selectedBankId!,
      branchIds:      _selectedBranchIds.toList(),
      accountNumber:  _accountCtrl.text.trim(),
      openingBalance: double.parse(_balanceCtrl.text.trim()),
    );
    Navigator.pop(context);
  }

  Widget _buildBankDropdown(List<BankHeadModel> banks) {
    final selected = banks.where((b) => b.id == _selectedBankId).firstOrNull;
    return KeyboardDropdown<BankHeadModel>(
      filter: (f) => banks
          .where((b) => b.bankName.toLowerCase().contains(f.toLowerCase()))
          .toList(),
      selectedItem: selected,
      itemAsString: (b) => b.bankName,
      compareFn: (a, b) => a.id == b.id,
      onSelected: (b) => setState(() => _selectedBankId = b?.id),
      searchHint: 'Search bank...',
      decoration: _decor('Bank *', AppIcons.accountBalanceOutlined).copyWith(
        errorText:
            _submitted && _selectedBankId == null ? 'Select a bank' : null,
      ),
    );
  }

  Widget _buildBranchDropdown() {
    // Sirf active branches — aik account multiple branches ko assign ho sakta hai.
    final branches = ref
        .watch(branchProvider)
        .branches
        .where((b) => b.isActive)
        .toList();
    final noneSelected = _submitted && _selectedBranchIds.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Branches * (select one or more)',
            style: TextStyle(
                fontSize: 13,
                color: noneSelected ? Colors.red : const Color(0xFF8A8FA3))),
        const SizedBox(height: 6),
        Container(
          constraints: const BoxConstraints(maxHeight: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: noneSelected ? Colors.red : const Color(0xFFE7E9F0)),
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final b in branches)
                CheckboxListTile(
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(b.branchName,
                      style: const TextStyle(fontSize: 13)),
                  value: _selectedBranchIds.contains(b.id),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _selectedBranchIds.add(b.id);
                    } else {
                      _selectedBranchIds.remove(b.id);
                    }
                  }),
                ),
            ],
          ),
        ),
        if (noneSelected)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Select at least one branch',
                style: TextStyle(fontSize: 12, color: Colors.red)),
          ),
        if (_selectedBranchIds.length > 1)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
                'Opening balance is applied to the first selected branch; the others start at 0.',
                style: TextStyle(fontSize: 11, color: Color(0xFF8A8FA3))),
          ),
      ],
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String icon,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    bool required = false,
    bool isNumeric = false,
  }) {
    return TextFormField(cursorHeight: 16, 
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      decoration: _decor(label, icon),
      validator: (v) {
        if (required && (v == null || v.trim().isEmpty)) {
          return '$label is required';
        }
        if (isNumeric && v != null && v.trim().isNotEmpty) {
          if (double.tryParse(v.trim()) == null) {
            return 'Enter a valid number';
          }
        }
        return null;
      },
    );
  }

  InputDecoration _decor(String label, String icon) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 13),
        prefixIcon: TextFieldIcon(icon, size: 24, color: const Color(0xFF8A8FA3)),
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
            borderSide:
                const BorderSide(color: AppColors.lightPrimary, width: 1.5)),
      );
}
