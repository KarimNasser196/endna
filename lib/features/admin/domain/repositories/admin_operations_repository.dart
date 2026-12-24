import '../../../../core/error/api_result.dart';
import '../entities/admin_operations.dart';

abstract interface class AdminOperationsRepository {
  Future<ApiResult<AdminOperations>> getOperations();
  Future<ApiResult<void>> reviewTopup({
    required String id,
    required bool approve,
    String? rejectionReason,
  });
  Future<ApiResult<void>> adjustBalance({
    required String restaurantId,
    required int amountDeltaPiasters,
    required String reason,
  });
  Future<ApiResult<void>> setRestaurantStatus({
    required String restaurantId,
    required String status,
    required int commissionRateBps,
  });
  Future<ApiResult<void>> reviewOffer({
    required String id,
    required bool approve,
  });
  Future<ApiResult<void>> resolveFailedDelivery({
    required String orderId,
    required bool captureCommission,
    required bool refundCustomer,
    required String reason,
  });
  Future<ApiResult<void>> updateComplaint({
    required String id,
    required String status,
  });
  Future<ApiResult<void>> setReviewHidden({
    required String id,
    required bool hidden,
  });
}
