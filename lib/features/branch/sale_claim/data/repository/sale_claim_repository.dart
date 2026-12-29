import '../../../branch_stock_inventory/data/model/branch_stock_model.dart';
import '../datasource/sale_claim_datasource.dart';
import '../model/sale_claim_model.dart';

class SaleClaimRepository {
  final SaleClaimDatasource _datasource;
  SaleClaimRepository(this._datasource);

  Future<void> createClaim({
    required String branchId,
    required String headOfficeId,
    required BranchStockModel stock,
    required int quantity,
    required String reason,
    required String shoeCondition,
    required DateTime claimDate,
    String? counterId,
    String? claimedBy,
  }) => _datasource.createClaim(
    branchId: branchId,
    headOfficeId: headOfficeId,
    stock: stock,
    quantity: quantity,
    reason: reason,
    shoeCondition: shoeCondition,
    claimDate: claimDate,
    counterId: counterId,
    claimedBy: claimedBy,
  );

  Future<List<SaleClaimModel>> getBranchClaims(String branchId,
          {String? counterId}) =>
      _datasource.fetchBranchClaims(branchId, counterId: counterId);

  Future<List<SaleClaimModel>> getIncomingClaims(String headOfficeId) =>
      _datasource.fetchIncomingClaims(headOfficeId);

  Future<void> approveClaim(
    String claimId, {
    String? reviewedBy,
    String? remarks,
  }) => _datasource.approveClaim(
    claimId,
    reviewedBy: reviewedBy,
    remarks: remarks,
  );

  Future<void> rejectClaim(
    String claimId, {
    String? reviewedBy,
    String? remarks,
  }) => _datasource.rejectClaim(
    claimId,
    reviewedBy: reviewedBy,
    remarks: remarks,
  );
}
