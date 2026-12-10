import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/data/model/user_model.dart';
import '../providers/user_provider.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';

/// Head office (superadmin) kisi user ka username / email / phone edit karta hai.
class EditUserDialog extends ConsumerStatefulWidget {
  final UserModel user;
  const EditUserDialog({super.key, required this.user});

  @override
  ConsumerState<EditUserDialog> createState() => _EditUserDialogState();
}

class _EditUserDialogState extends ConsumerState<EditUserDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _usernameCtrl = TextEditingController(text: widget.user.username);
  late final _emailCtrl = TextEditingController(text: widget.user.email);
  late final _phoneCtrl = TextEditingController(text: widget.user.phoneNumber);
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscure = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final u = widget.user;
    final notifier = ref.read(userProvider.notifier);
    final detailsChanged =
        _usernameCtrl.text.trim() != u.username ||
        _emailCtrl.text.trim().toLowerCase() != u.email.trim().toLowerCase() ||
        _phoneCtrl.text.trim() != u.phoneNumber;
    final newPassword = _passCtrl.text;
    if (!detailsChanged && newPassword.isEmpty) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    String? err;
    if (detailsChanged) {
      err = await notifier.editUserDetails(
        user: u,
        username: _usernameCtrl.text,
        email: _emailCtrl.text,
        phoneNumber: _phoneCtrl.text,
      );
    }
    if (err == null && newPassword.isNotEmpty) {
      err = await notifier.changeUserPassword(
        userId: u.id,
        newPassword: newPassword,
      );
      // Details save ho chuki hon to dialog dobara unhe na bheje.
      if (err != null && detailsChanged) {
        err = 'Details saved, but the password was not changed: $err';
      }
    }
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context);
      AppToast.success(
        newPassword.isNotEmpty
            ? (detailsChanged
                  ? 'User and password updated'
                  : 'Password changed')
            : 'User updated',
      );
    } else {
      setState(() {
        _saving = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const AppIcon(
            AppIcons.editOutlined,
            color: AppColors.lightPrimary,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Edit User — ${widget.user.username}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
            ),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                TextFormField(
                  cursorHeight: 16,
                  controller: _usernameCtrl,
                  decoration: _decor('Username *', AppIcons.personOutline),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Username is required'
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  cursorHeight: 16,
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _decor('Email *', AppIcons.emailOutlined),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Email is required';
                    }
                    if (!RegExp(
                      r'^[\w\.\-+]+@([\w\-]+\.)+[\w\-]{2,}$',
                    ).hasMatch(v.trim())) {
                      return 'Enter a valid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  cursorHeight: 16,
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: _decor(
                    'Phone Number',
                    AppIcons.phoneOutlined,
                  ).copyWith(hintText: '0300-0000000'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  cursorHeight: 16,
                  controller: _passCtrl,
                  obscureText: _obscure,
                  decoration: _decor('New Password', AppIcons.lockOutline)
                      .copyWith(
                        hintText: 'Leave blank to keep current password',
                        suffixIcon: IconButton(
                          icon: TextFieldIcon(
                            _obscure
                                ? AppIcons.visibilityOffOutlined
                                : AppIcons.visibilityOutlined,
                            color: const Color(0xFF8A8FA3),
                            size: 24,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                  validator: (v) => (v != null && v.isNotEmpty && v.length < 6)
                      ? 'Minimum 6 characters'
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  cursorHeight: 16,
                  controller: _confirmCtrl,
                  obscureText: _obscure,
                  decoration: _decor('Confirm Password', AppIcons.lockOutline),
                  validator: (v) =>
                      (_passCtrl.text.isNotEmpty && v != _passCtrl.text)
                      ? 'Passwords do not match'
                      : null,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Changing the email changes the login email for this user.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8A8FA3)),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.redAccent),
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
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.lightPrimary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}

InputDecoration _decor(String label, String icon) => InputDecoration(
  labelText: label,
  labelStyle: const TextStyle(fontSize: 13),
  prefixIcon: TextFieldIcon(icon, size: 24, color: const Color(0xFF8A8FA3)),
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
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
    borderSide: const BorderSide(color: AppColors.lightPrimary, width: 1.5),
  ),
  errorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: Colors.redAccent),
  ),
  focusedErrorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
  ),
);
