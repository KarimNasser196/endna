import '../../domain/entities/admin_operations.dart';

abstract interface class AdminOperationsDataSource {
  Future<AdminOperations> fetchOperations();
  Future<void> reviewTopup({
    required String id,
    required bool approve,
    String? rejectionReason,
  });
  Future<void> adjustBalance({
    required String restaurantId,
    required int amountDeltaPiasters,
    required String reason,
  });
  Future<void> setRestaurantStatus({
    required String restaurantId,
    required String status,
    required int commissionRateBps,
  });
  Future<void> reviewOffer({required String id, required bool approve});
  Future<void> resolveFailedDelivery({
    required String orderId,
    required bool captureCommission,
    required bool refundCustomer,
    required String reason,
  });
  Future<void> updateComplaint({required String id, required String status});
  Future<void> setReviewHidden({required String id, required bool hidden});
}
