import 'printer_head_model.dart';

class AssignPrinterModel {
  final String id;
  final String branchId;
  final String? counterId;
  final String counterName;
  final String branchName;
  final String branchAddress;
  final String branchCity;
  final String printerHeadId;
  final String printerName;
  final String printerImageUrl;
  final String printerAddress;
  final String printerPhone;
  final DateTime createdAt;

  /// Poora printer head (receipt design screen ke liye).
  final PrinterHeadModel? head;

  /// "Branch · Counter 1" (counter-wise printer) ya sirf branch ka naam.
  String get label => counterName.isEmpty ? branchName : '$branchName · $counterName';

  AssignPrinterModel({
    required this.id,
    required this.branchId,
    this.counterId,
    this.counterName = '',
    required this.branchName,
    this.branchAddress = '',
    this.branchCity = '',
    required this.printerHeadId,
    required this.printerName,
    this.printerImageUrl = '',
    this.printerAddress = '',
    this.printerPhone = '',
    required this.createdAt,
    this.head,
  });

  factory AssignPrinterModel.fromMap(Map<String, dynamic> map) {
    final branch  = map['branches']      as Map<String, dynamic>? ?? {};
    final printer = map['printer_heads'] as Map<String, dynamic>? ?? {};
    final counter = map['branch_counters'] as Map<String, dynamic>? ?? {};

    return AssignPrinterModel(
      id:              map['id']             as String,
      branchId:        map['branch_id']      as String,
      counterId:       map['counter_id']     as String?,
      counterName:     counter['name']       as String? ?? '',
      branchName:      branch['branch_name'] as String? ?? '',
      branchAddress:   branch['address']     as String? ?? '',
      branchCity:      branch['city']        as String? ?? '',
      printerHeadId:   map['printer_head_id'] as String,
      printerName:     printer['name']       as String? ?? '',
      printerImageUrl: printer['image_url']  as String? ?? '',
      printerAddress:  printer['address']    as String? ?? '',
      printerPhone:    printer['phone_number'] as String? ?? '',
      createdAt:       DateTime.parse(map['created_at'] as String),
      head: printer.isEmpty ? null : PrinterHeadModel.fromMap(printer),
    );
  }
}
