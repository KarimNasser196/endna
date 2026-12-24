import '../../../../core/error/api_result.dart';
import '../entities/admin_operations.dart';
import '../repositories/admin_operations_repository.dart';

class GetAdminOperations {
  const GetAdminOperations(this._repository);
  final AdminOperationsRepository _repository;
  Future<ApiResult<AdminOperations>> call() => _repository.getOperations();
}

class ReviewTopup {
  const ReviewTopup(this._repository);
  final AdminOperationsRepository _repository;
  Future<ApiResult<void>> call({
    required String id,
    required bool approve,
    String? rejectionReason,
  }) => _repository.reviewTopup(
    id: id,
    approve: approve,
    rejectionReason: rejectionReason,
  );
}

class AdjustCommissionBalance {
  const AdjustCommissionBalance(this._repository);
  final AdminOperationsRepository _repository;
  Future<ApiResult<void>> call({
    required String restaurantId,
    required int amountDeltaPiasters,
    required String reason,
  }) => _repository.adjustBalance(
    restaurantId: restaurantId,
    amountDeltaPiasters: amountDeltaPiasters,
    reason: reason,
  );
}

class SetRestaurantStatus {
  const SetRestaurantStatus(this._repository);
  final AdminOperationsRepository _repository;
  Future<ApiResult<void>> call({
    required String restaurantId,
    required String status,
    required int commissionRateBps,
  }) => _repository.setRestaurantStatus(
    restaurantId: restaurantId,
    status: status,
    commissionRateBps: commissionRateBps,
  );
}

class ReviewOffer {
  const ReviewOffer(this._repository);
  final AdminOperationsRepository _repository;
  Future<ApiResult<void>> call({required String id, required bool approve}) =>
      _repository.reviewOffer(id: id, approve: approve);
}

class ResolveFailedDelivery {
  const ResolveFailedDelivery(this._repository);
  final AdminOperationsRepository _repository;
  Future<ApiResult<void>> call({
    required String orderId,
    required bool captureCommission,
    required bool refundCustomer,
    required String reason,
  }) => _repository.resolveFailedDelivery(
    orderId: orderId,
    captureCommission: captureCommission,
    refundCustomer: refundCustomer,
    reason: reason,
  );
}

class UpdateComplaint {
  const UpdateComplaint(this._repository);
  final AdminOperationsRepository _repository;
  Future<ApiResult<void>> call({required String id, required String status}) =>
      _repository.updateComplaint(id: id, status: status);
}

class SetReviewHidden {
  const SetReviewHidden(this._repository);
  final AdminOperationsRepository _repository;
  Future<ApiResult<void>> call({required String id, required bool hidden}) =>
      _repository.setReviewHidden(id: id, hidden: hidden);
}
