import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/service/realtime/insert_notification_stream.dart';
import 'package:safishoe_app/core/service/realtime/table_changes_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../superadmin/shared/current_head_office_provider.dart';
import '../../../branch_counters/presentation/branch_counter_providers.dart'
    show myCounterIdProvider;
import '../../../shared/current_branch_provider.dart';
import '../../data/datasource/sale_claim_datasource.dart';
import '../../data/model/sale_claim_model.dart';
import '../../data/repository/sale_claim_repository.dart';

final saleClaimRepositoryProvider = Provider<SaleClaimRepository>(
  (_) => SaleClaimRepository(SaleClaimDatasource(Supabase.instance.client)),
);

/// Is branch ke apne claims.
final branchSaleClaimsProvider = FutureProvider<List<SaleClaimModel>>((ref) {
  // Realtime — Head Office approve/reject kare to reload.
  final branchId = ref.watch(currentBranchIdProvider);
  ref.watch(
    filteredTableChangesProvider((
      table: 'sale_claims',
      column: 'branch_id',
      value: branchId,
    )),
  );
  if (branchId.isEmpty) return const [];
  // Counter par assign manager ko sirf apne counter ke claims.
  return ref
      .watch(saleClaimRepositoryProvider)
      .getBranchClaims(branchId, counterId: ref.watch(myCounterIdProvider));
});

/// Head Office ko sab branches se aaye claims.
final incomingSaleClaimsProvider = FutureProvider<List<SaleClaimModel>>((
  ref,
) async {
  // Realtime — nayi claim aate hi list + sidebar badge reload.
  ref.watch(tableChangesProvider('sale_claims'));
  final headOfficeId = await ref.watch(headOfficeIdProvider.future);
  if (headOfficeId.isEmpty) return const [];
  return ref.watch(saleClaimRepositoryProvider).getIncomingClaims(headOfficeId);
});

/// Branch se naya claim aate hi claim number emit karta hai — Head Office
/// dashboard isay notification ki tarah dikhata hai taake claim jaldi dekhe.
final incomingSaleClaimNotifyProvider = StreamProvider<String>((ref) {
  final headOfficeId = ref.watch(currentHeadOfficeIdProvider);
  return insertNotificationStream(
    ref,
    channelName: 'incoming-sale-claim:$headOfficeId',
    table: 'sale_claims',
    column: 'head_office_id',
    value: headOfficeId,
    numberField: 'claim_number',
  );
});
