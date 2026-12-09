import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../branch/sale_exchange/data/model/sale_exchange_model.dart';
import '../../../../branch/sale_exchange/presentation/provider/sale_exchange_provider.dart';
import '../../../../branch/sale_invoice/data/model/sale_invoice_model.dart';
import '../../../../branch/sale_invoice/presentation/provider/sale_invoice_provider.dart';
import '../../../../branch/sale_return/data/model/sale_return_model.dart';
import '../../../../branch/sale_return/presentation/provider/sale_return_provider.dart';
import '../../../../branch/shared/current_branch_provider.dart';
import '../../../profile/presentation/providers/salesman_profile_provider.dart';

/// Logged-in salesman ki apni `employee_salary.id` — sale/return/exchange ki
/// `salesman_id` isi ko point karti hai, login user id ko nahi.
final currentSalesmanIdProvider = FutureProvider<String>((ref) async {
  final profile = await ref.watch(salesmanProfileProvider.future);
  return profile?.id ?? '';
});

final mySalesProvider = FutureProvider<List<SaleInvoiceModel>>((ref) async {
  final branchId = ref.watch(currentBranchIdProvider);
  final salesmanId = await ref.watch(currentSalesmanIdProvider.future);
  if (branchId.isEmpty || salesmanId.isEmpty) return const [];
  return ref
      .read(saleInvoiceRepositoryProvider)
      .getInvoicesBySalesman(branchId, salesmanId);
});

final myReturnsProvider = FutureProvider<List<SaleReturnModel>>((ref) async {
  final branchId = ref.watch(currentBranchIdProvider);
  final salesmanId = await ref.watch(currentSalesmanIdProvider.future);
  if (branchId.isEmpty || salesmanId.isEmpty) return const [];
  return ref
      .read(saleReturnRepositoryProvider)
      .getReturnsBySalesman(branchId, salesmanId);
});

final myExchangesProvider = FutureProvider<List<SaleExchangeModel>>((ref) async {
  final branchId = ref.watch(currentBranchIdProvider);
  final salesmanId = await ref.watch(currentSalesmanIdProvider.future);
  if (branchId.isEmpty || salesmanId.isEmpty) return const [];
  return ref
      .read(saleExchangeRepositoryProvider)
      .getExchangesBySalesman(branchId, salesmanId);
});
