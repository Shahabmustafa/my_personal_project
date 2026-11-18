import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/service/realtime/table_changes_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/company_payment_datasource.dart';

final companyPaymentDatasourceProvider = Provider<CompanyPaymentDatasource>(
  (ref) => CompanyPaymentDatasource(Supabase.instance.client),
);

/// Chuni hui company ka baqaya.
final companyBalanceProvider = FutureProvider.family<double, String>((ref, id) {
  ref.watch(tableChangesProvider('companies'));
  return ref.read(companyPaymentDatasourceProvider).fetchBalance(id);
});

final companyPaymentsProvider = FutureProvider<List<CompanyPayment>>((ref) {
  ref.watch(tableChangesProvider('company_payments'));
  return ref.read(companyPaymentDatasourceProvider).fetchPayments();
});

final headOfficeCashInHandProvider = FutureProvider<double>((ref) {
  ref.watch(tableChangesProvider('head_office_cash_counter'));
  return ref.read(companyPaymentDatasourceProvider).fetchCashInHand();
});
