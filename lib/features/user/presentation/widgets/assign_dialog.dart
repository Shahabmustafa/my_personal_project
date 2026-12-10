import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/data/model/user_model.dart';
import '../../../superadmin/branch/presentation/providers/branch_provider.dart';
import '../../../superadmin/head_office/presentation/providers/head_office_provider.dart';
import '../providers/user_provider.dart';

class AssignDialog extends ConsumerStatefulWidget {
  final UserModel user;
  const AssignDialog({super.key, required this.user});

  @override
  ConsumerState<AssignDialog> createState() => _AssignDialogState();
}

class _AssignDialogState extends ConsumerState<AssignDialog> {
  late List<String> _selectedBranches;
  late List<String> _selectedHeadOffices;

  // Sirf superadmin/supervisor multiple branches rakh sakte hain. Baaki roles
  // sirf 1 branch le sakte hain — DB trigger bhi isi ko enforce karta hai.
  bool get _isUnrestricted =>
      widget.user.isSuperAdmin || widget.user.isSupervisor;
  bool get _showBranches => true;
  // Head office sirf superadmin ko assign hota hai.
  bool get _showHeadOffices => widget.user.isSuperAdmin;

  @override
  void initState() {
    super.initState();
    _selectedBranches = List.from(widget.user.branchIds);
    _selectedHeadOffices = List.from(widget.user.headOfficeIds);
  }

  @override
  Widget build(BuildContext context) {
    final branches = ref.watch(branchProvider).branches;
    final headOffices = ref.watch(headOfficeProvider).headOffices;

    return AlertDialog(
      title: Text(
        'Assign — ${widget.user.username}',
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_isUnrestricted)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'This role is limited to a single branch.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8A8FA3),
                    ),
                  ),
                ),

              // Branches section
              if (_showBranches) ...[
                const Text(
                  'Branches',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                if (branches.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No branches available',
                      style: TextStyle(color: Color(0xFF8A8FA3), fontSize: 13),
                    ),
                  )
                else
                  ...branches.map(
                    (b) => CheckboxListTile(
                      dense: true,
                      title: Text(
                        b.branchName,
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        b.city,
                        style: const TextStyle(fontSize: 11),
                      ),
                      value: _selectedBranches.contains(b.id),
                      activeColor: AppColors.lightPrimary,
                      onChanged: (v) => setState(() {
                        if (v != true) {
                          _selectedBranches.remove(b.id);
                        } else if (_isUnrestricted) {
                          _selectedBranches.add(b.id);
                        } else {
                          // Restricted roles: sirf ek hi branch select ho sakti hai
                          _selectedBranches
                            ..clear()
                            ..add(b.id);
                        }
                      }),
                    ),
                  ),
              ],

              if (_showHeadOffices && _showBranches) const Divider(height: 24),

              // Head Offices section (sirf superadmin)
              if (_showHeadOffices) ...[
                const Text(
                  'Head Offices',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                if (headOffices.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No head offices available',
                      style: TextStyle(color: Color(0xFF8A8FA3), fontSize: 13),
                    ),
                  )
                else
                  ...headOffices.map(
                    (h) => CheckboxListTile(
                      dense: true,
                      title: Text(
                        h.headOfficeName,
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        h.city,
                        style: const TextStyle(fontSize: 11),
                      ),
                      value: _selectedHeadOffices.contains(h.id),
                      activeColor: AppColors.lightPrimary,
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _selectedHeadOffices.add(h.id);
                        } else {
                          _selectedHeadOffices.remove(h.id);
                        }
                      }),
                    ),
                  ),
              ],
            ],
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
          ),
          onPressed: () async {
            final notifier = ref.read(userProvider.notifier);
            var ok = true;
            if (ok && _showBranches) {
              ok = await notifier.assignBranchesToUser(
                userId: widget.user.id,
                branchIds: _selectedBranches,
              );
            }
            if (ok && _showHeadOffices) {
              ok = await notifier.assignHeadOfficesToUser(
                userId: widget.user.id,
                headOfficeIds: _selectedHeadOffices,
              );
            }
            if (!context.mounted) return;
            if (!ok) {
              final error =
                  ref.read(userProvider).errorMessage ??
                  'Failed to save assignment';
              AppToast.error(error);
              return;
            }
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
