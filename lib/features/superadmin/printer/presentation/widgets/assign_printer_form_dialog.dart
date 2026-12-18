import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/app_dropdown.dart';
import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/widget/text_field_icon.dart';
import '../../../branch/data/model/branch_model.dart';
import '../../../../branch/branch_counters/data/branch_counter_model.dart';
import '../../../../branch/branch_counters/presentation/branch_counter_providers.dart';
import '../../../branch/presentation/providers/branch_provider.dart';
import '../../data/models/assign_printer_model.dart';
import '../providers/printer_providers.dart';

/// Ek hi dialog: branch chuno + logo / name / address / phone bharo.
/// Save par wo printer us branch ko khud assign ho jata hai (ek branch ka ek
/// hi printer). [existing] ho to isi branch ka printer edit hota hai.
class AssignPrinterFormDialog extends ConsumerStatefulWidget {
  final AssignPrinterModel? existing;

  /// Pehle se assigned "branchId|counterId" (counter nahi to khali) — ek
  /// branch/counter ka ek hi printer.
  final Set<String> takenKeys;

  const AssignPrinterFormDialog({
    super.key,
    this.existing,
    this.takenKeys = const {},
  });

  @override
  ConsumerState<AssignPrinterFormDialog> createState() =>
      _AssignPrinterFormDialogState();
}

class _AssignPrinterFormDialogState
    extends ConsumerState<AssignPrinterFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;

  String? _branchId;
  String? _counterId;
  String? _counterError;
  String? _branchError;
  Uint8List? _imageBytes;
  String? _imageMime;
  String? _imageFileName;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.printerName ?? '');
    _addressCtrl = TextEditingController(text: e?.printerAddress ?? '');
    _phoneCtrl = TextEditingController(text: e?.printerPhone ?? '');
    _branchId = e?.branchId;
    _counterId = e?.counterId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(branchProvider.notifier).loadAllBranches();
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final ext = picked.name.split('.').last.toLowerCase();
      final safeName = picked.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _imageMime = ext == 'png' ? 'image/png' : 'image/jpeg';
        _imageFileName = '${DateTime.now().millisecondsSinceEpoch}_$safeName';
      });
    } catch (e) {
      _snack('Could not select the image: ${friendlyError(e)}', Colors.red);
    }
  }

  Future<void> _submit() async {
    setState(() => _branchError = _branchId == null ? 'Select a branch' : null);
    if (_branchId == null) return;
    // Branch ke 2+ counters hon to counter chunna zaroori hai (har counter ka
    // alag printer); ek counter ho to printer poori branch ka.
    final counters =
        ref.read(branchCountersProvider(_branchId!)).value ?? const <BranchCounter>[];
    final needCounter = counters.length > 1;
    final counterId = needCounter ? _counterId : null;
    setState(() => _counterError =
        needCounter && counterId == null ? 'Select a counter' : null);
    if (needCounter && counterId == null) return;
    if (!_formKey.currentState!.validate()) return;
    if (!_isEdit && widget.takenKeys.contains('$_branchId|${counterId ?? ''}')) {
      setState(() => _counterError = 'A printer is already assigned here');
      return;
    }

    setState(() => _saving = true);
    try {
      final repo = ref.read(printerRepositoryProvider);
      String? imageUrl;
      if (_imageBytes != null && _imageFileName != null) {
        imageUrl = await repo.uploadImage(
          fileName: _imageFileName!,
          bytes: _imageBytes!,
          mimeType: _imageMime ?? 'image/jpeg',
        );
      }
      await repo.saveBranchPrinter(
        branchId: _branchId!,
        name: _nameCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        phoneNumber: _phoneCtrl.text.trim(),
        imageUrl: imageUrl,
        counterId: counterId,
      );
      ref.invalidate(assignedPrintersProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack(friendlyError(e, prefix: 'Error: '), Colors.red);
    }
  }

  void _snack(String msg, Color color) {
    if (!mounted) return;
    color == Colors.red ? AppToast.error(msg) : AppToast.success(msg);
  }

  @override
  Widget build(BuildContext context) {
    final branches = ref
        .watch(branchProvider)
        .branches
        .where((b) => b.isActive && !widget.takenKeys.contains('${b.id}|'))
        .toList();
    final selectedBranch =
        branches.where((b) => b.id == _branchId).firstOrNull;
    final existingLogo = widget.existing?.printerImageUrl ?? '';

    return AlertDialog(
      title: Text(
        _isEdit ? 'Edit Branch Printer' : 'Assign Printer to Branch',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Branch
                _isEdit
                    ? _readOnlyBranch(widget.existing!.branchName)
                    : AppSearchDropdown<BranchModel>(
                        label: 'Branch',
                        isRequired: true,
                        items: branches,
                        selectedItem: selectedBranch,
                        itemLabel: (b) => b.branchName,
                        prefixIcon:
                            const TextFieldIcon(AppIcons.storeOutlined, size: 24),
                        errorText: _branchError,
                        onChanged: (b) => setState(() {
                          _branchId = b?.id;
                          _counterId = null;
                          _branchError = null;
                          _counterError = null;
                        }),
                      ),
                _counterField(),
                const SizedBox(height: 14),

                // Logo
                GestureDetector(
                  onTap: _saving ? null : _pickImage,
                  child: Container(
                    height: 120,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F8FC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: const Color(0xFFE7E9F0), width: 1.5),
                    ),
                    child: _imageBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: Image.memory(_imageBytes!,
                                fit: BoxFit.contain, width: double.infinity),
                          )
                        : existingLogo.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(9),
                                child: Image.network(existingLogo,
                                    fit: BoxFit.contain,
                                    width: double.infinity,
                                    errorBuilder: (_, __, ___) =>
                                        const _LogoHint()),
                              )
                            : const _LogoHint(),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _imageBytes != null || existingLogo.isNotEmpty
                      ? 'Logo selected — tap to change'
                      : 'Logo (optional)',
                  style:
                      const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3)),
                ),
                const SizedBox(height: 14),

                _field(_nameCtrl, 'Name *', AppIcons.printOutlined),
                const SizedBox(height: 12),
                _field(_addressCtrl, 'Address *', AppIcons.locationOnOutlined),
                const SizedBox(height: 12),
                _field(_phoneCtrl, 'Phone Number *', AppIcons.phoneOutlined,
                    keyboardType: TextInputType.phone),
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
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : Text(_isEdit ? 'Save' : 'Assign'),
        ),
      ],
    );
  }

  /// Branch ke 2+ counters hon tabhi dikhta hai.
  Widget _counterField() {
    final id = _branchId;
    if (id == null) return const SizedBox.shrink();
    final counters =
        ref.watch(branchCountersProvider(id)).value ?? const <BranchCounter>[];
    if (counters.length < 2) return const SizedBox.shrink();
    if (_isEdit) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: _readOnlyField('Counter', widget.existing!.counterName),
      );
    }
    final selected = counters.where((c) => c.id == _counterId).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: AppSearchDropdown<BranchCounter>(
        label: 'Counter',
        isRequired: true,
        items: counters,
        selectedItem: selected,
        itemLabel: (c) => c.name,
        prefixIcon: const TextFieldIcon(AppIcons.storeOutlined, size: 24),
        errorText: _counterError,
        onChanged: (c) => setState(() {
          _counterId = c?.id;
          _counterError = null;
        }),
      ),
    );
  }

  Widget _readOnlyField(String label, String value) => InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          prefixIcon: const TextFieldIcon(AppIcons.storeOutlined, size: 24),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(value, style: const TextStyle(fontSize: 14)),
      );

  Widget _readOnlyBranch(String name) => InputDecorator(
        decoration: InputDecoration(
          labelText: 'Branch',
          isDense: true,
          prefixIcon: const TextFieldIcon(AppIcons.storeOutlined, size: 24),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(name, style: const TextStyle(fontSize: 14)),
      );

  Widget _field(
    TextEditingController c,
    String label,
    String icon, {
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      cursorHeight: 16,
      controller: c,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 13),
        prefixIcon: TextFieldIcon(icon, size: 24, color: const Color(0xFF8A8FA3)),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.lightPrimary, width: 1.5),
        ),
      ),
      validator: (v) => (v == null || v.trim().isEmpty)
          ? '${label.replaceAll(' *', '')} is required'
          : null,
    );
  }
}

class _LogoHint extends StatelessWidget {
  const _LogoHint();

  @override
  Widget build(BuildContext context) => const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(AppIcons.addPhotoAlternateOutlined,
              size: 34, color: Color(0xFF8A8FA3)),
          SizedBox(height: 8),
          Text('Tap to select logo',
              style: TextStyle(fontSize: 12, color: Color(0xFF8A8FA3))),
        ],
      );
}
