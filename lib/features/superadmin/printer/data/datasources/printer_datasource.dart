import 'package:safishoe_app/core/db/soft_delete.dart';
import 'dart:typed_data';
import 'package:safishoe_app/core/service/print/receipt_options.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/printer_head_model.dart';
import '../models/assign_printer_model.dart';

class PrinterDatasource {
  final SupabaseClient _client;
  PrinterDatasource(this._client);

  static const _bucket = 'printer-images';

  Future<String> uploadImage({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final path = 'printer-heads/$fileName';
    await _client.storage.from(_bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: mimeType, upsert: true),
        );
    return _client.storage.from(_bucket).getPublicUrl(path);
  }

  // ─── PRINTER HEADS ───────────────────────────────────────────────────────────

  Future<List<PrinterHeadModel>> fetchPrinterHeads() async {
    final response = await _client
        .from('printer_heads')
        .select('*')
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);

    return (response as List)
        .map((e) => PrinterHeadModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> insertPrinterHead({
    required String name,
    required String imageUrl,
    required String address,
    required String phoneNumber,
  }) async {
    await _client.from('printer_heads').insert({
      'name':         name,
      'image_url':    imageUrl,
      'address':      address,
      'phone_number': phoneNumber,
    });
  }

  Future<void> updatePrinterDesign({
    required String id,
    required String logoPosition,
    required bool showLogo,
    required bool showName,
    required bool showPhone,
    required bool showAddress,
    required ReceiptOptions options,
  }) async {
    await _client.from('printer_heads').update({
      'logo_position': logoPosition,
      'show_logo':     showLogo,
      'show_name':     showName,
      'show_phone':    showPhone,
      'show_address':  showAddress,
      'receipt_options': options.toMap(),
    }).eq('id', id);
  }

  Future<void> deletePrinterHead(String id) async {
    await _client.from('printer_heads').update(softDeleted()).eq('id', id);
  }

  // ─── ASSIGN PRINTER ──────────────────────────────────────────────────────────

  Future<List<AssignPrinterModel>> fetchAssignedPrinters() async {
    final response = await _client
        .from('assign_printer')
        .select(
          '*, branches(branch_name, address, city), branch_counters(name), printer_heads(*)',
        )
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);

    return (response as List)
        .map((e) => AssignPrinterModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> insertAssignPrinter({
    required String branchId,
    required String printerHeadId,
    String? counterId,
  }) async {
    await _client.from('assign_printer').insert({
      'branch_id':       branchId,
      'counter_id':      counterId,
      'printer_head_id': printerHeadId,
    });
  }

  /// Branch ka printer (logo / name / address / phone) ek hi jagah se save.
  /// Branch ko pehle se printer assigned ho to usi ka head update hota hai
  /// (assign row wahi rehti hai — purani invoices ka printer_id nahi tootta),
  /// warna naya head ban kar branch ko assign ho jata hai.
  /// [imageUrl] null ho to purana logo rehta hai.
  Future<void> saveBranchPrinter({
    required String branchId,
    required String name,
    required String address,
    required String phoneNumber,
    String? imageUrl,
    String? counterId,
  }) async {
    // Counter-wise: branch ke 2+ counters hon to har counter ka apna printer.
    var q = _client
        .from('assign_printer')
        .select('printer_head_id')
        .isFilter('deleted_at', null)
        .eq('branch_id', branchId);
    q = counterId == null
        ? q.isFilter('counter_id', null)
        : q.eq('counter_id', counterId);
    final existing = await q.order('created_at').limit(1).maybeSingle();

    if (existing != null) {
      await _client.from('printer_heads').update({
        'name':         name,
        'address':      address,
        'phone_number': phoneNumber,
        if (imageUrl != null) 'image_url': imageUrl,
      }).eq('id', existing['printer_head_id'] as String);
      return;
    }

    final head = await _client.from('printer_heads').insert({
      'name':         name,
      'image_url':    imageUrl ?? '',
      'address':      address,
      'phone_number': phoneNumber,
    }).select('id').single();
    try {
      await _client.from('assign_printer').insert({
        'branch_id':       branchId,
        'counter_id':      counterId,
        'printer_head_id': head['id'] as String,
      });
    } catch (_) {
      // Assign fail ho to adhoora (be-branch) head na bache.
      await _client.from('printer_heads').delete().eq('id', head['id'] as String);
      rethrow;
    }
  }

  /// Assignment hatane par uska printer head bhi hat jata hai (ab heads ki
  /// alag screen nahi — warna be-branch head bekar pare rehte).
  Future<void> deleteAssignPrinter(String id) async {
    final row = await _client
        .from('assign_printer')
        .select('printer_head_id')
        .isFilter('deleted_at', null)
        .eq('id', id)
        .maybeSingle();
    if (row == null) return;
    // printer_heads delete hone par assign_printer row cascade se hat jati hai.
    await _client
        .from('printer_heads').update(softDeleted())
        .eq('id', row['printer_head_id'] as String);
  }
}
