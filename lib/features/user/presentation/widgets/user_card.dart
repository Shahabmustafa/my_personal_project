import 'package:safishoe_app/core/widget/app_dropdown_style.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import '../../../auth/data/model/user_model.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';

class UserCard extends StatelessWidget {
  final UserModel user;
  final bool canEdit;
  final List<String> roles;
  final ValueChanged<String> onRoleChange;
  final VoidCallback onToggleActive;
  final VoidCallback onAssign;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const UserCard({
    super.key,
    required this.user,
    required this.canEdit,
    required this.roles,
    required this.onRoleChange,
    required this.onToggleActive,
    required this.onAssign,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: avatar + name + status
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFFEAEFFD),
                child: Text(
                  user.username.isNotEmpty
                      ? user.username[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                    color: AppColors.lightPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.username,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      user.email,
                      style: const TextStyle(
                        color: Color(0xFF8A8FA3),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusBadge(isActive: user.isActive),
            ],
          ),
          const SizedBox(height: 12),

          // Bottom row: role / actions
          if (canEdit)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: DropdownButtonFormField<String>(
                    icon: appDropdownIcon,
                    borderRadius: BorderRadius.circular(10),
                    focusColor: Colors.transparent,
                    key: ValueKey('role_${user.id}_${user.role}'),
                    initialValue: user.role,
                    decoration: _inputDecor('Role'),
                    isDense: true,
                    items: roles
                        .map(
                          (r) => DropdownMenuItem(
                            value: r,
                            child: Text(
                              _displayRole(r),
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) onRoleChange(v);
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _OutlineBtn(
                      icon: user.isActive
                          ? AppIcons.block
                          : AppIcons.checkCircleOutline,
                      label: user.isActive ? 'Deactivate' : 'Activate',
                      color: user.isActive ? Colors.redAccent : Colors.green,
                      onTap: onToggleActive,
                    ),
                    _OutlineBtn(
                      icon: AppIcons.link,
                      label: 'Assign',
                      color: AppColors.lightPrimary,
                      onTap: onAssign,
                    ),
                    _OutlineBtn(
                      icon: AppIcons.editOutlined,
                      label: 'Edit',
                      color: AppColors.lightPrimary,
                      onTap: onEdit,
                    ),
                    _OutlineBtn(
                      icon: AppIcons.deleteOutline,
                      label: 'Delete',
                      color: Colors.red.shade700,
                      onTap: onDelete,
                    ),
                  ],
                ),
              ],
            )
          else
            _RoleBadge(role: user.role),

          // Branch chips
          if (user.branchIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 6,
                children: [
                  if (user.branchIds.isNotEmpty)
                    _InfoChip(
                      icon: AppIcons.apartmentOutlined,
                      label: '${user.branchIds.length} branch(es)',
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────────

String _displayRole(String role) {
  const map = {
    'superadmin': 'Super Admin',
    'manager': 'Manager',
    'supervisor': 'Supervisor',
    'cashier': 'Cashier',
    'salesman': 'Salesman',
  };
  return map[role] ?? role;
}

InputDecoration _inputDecor(String label) => InputDecoration(
  labelText: label,
  labelStyle: const TextStyle(fontSize: 12),
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
    borderSide: const BorderSide(color: AppColors.lightPrimary),
  ),
);

class _StatusBadge extends StatelessWidget {
  final bool isActive;
  const _StatusBadge({required this.isActive});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFFEAF5E6) : const Color(0xFFFEECEC),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isActive ? 'Active' : 'Inactive',
        style: TextStyle(
          color: isActive ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  final String role;
  const _RoleBadge({required this.role});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEAEFFD),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _displayRole(role),
        style: const TextStyle(
          color: AppColors.lightPrimary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String icon;
  final String label;
  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8FC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 12, color: const Color(0xFF8A8FA3)),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3)),
          ),
        ],
      ),
    );
  }
}

class _OutlineBtn extends StatelessWidget {
  final String icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _OutlineBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: AppIcon(icon, size: 15, color: color),
      label: Text(label, style: TextStyle(fontSize: 12, color: color)),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        side: BorderSide(color: color),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
