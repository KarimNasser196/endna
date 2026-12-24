import '../../../../core/data/supabase_helpers.dart';
import '../../../../core/error/api_result.dart';
import '../../domain/entities/admin_operations.dart';
import '../../domain/repositories/admin_operations_repository.dart';
import '../datasources/admin_operations_datasource.dart';

class AdminOperationsRepositoryImpl implements AdminOperationsRepository {
  const AdminOperationsRepositoryImpl(this._dataSource);
  final AdminOperationsDataSource _dataSource;

  Future<ApiResult<void>> _run(Future<void> Function() action) async {
    try {
      await action();
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<AdminOperations>> getOperations() async {
    try {
      return ApiSuccess(await _dataSource.fetchOperations());
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> reviewTopup({
    required String id,
    required bool approve,
    String? rejectionReason,
  }) => _run(
    () => _dataSource.reviewTopup(
      id: id,
      approve: approve,
      rejectionReason: rejectionReason,
    ),
  );

  @override
  Future<ApiResult<void>> adjustBalance({
    required String restaurantId,
    required int amountDeltaPiasters,
    required String reason,
  }) => _run(
    () => _dataSource.adjustBalance(
      restaurantId: restaurantId,
      amountDeltaPiasters: amountDeltaPiasters,
      reason: reason,
    ),
  );

  @override
  Future<ApiResult<void>> setRestaurantStatus({
    required String restaurantId,
    required String status,
    required int commissionRateBps,
  }) => _run(
    () => _dataSource.setRestaurantStatus(
      restaurantId: restaurantId,
      status: status,
      commissionRateBps: commissionRateBps,
    ),
  );

  @override
  Future<ApiResult<void>> reviewOffer({
    required String id,
    required bool approve,
  }) => _run(() => _dataSource.reviewOffer(id: id, approve: approve));

  @override
  Future<ApiResult<void>> resolveFailedDelivery({
    required String orderId,
    required bool captureCommission,
    required bool refundCustomer,
    required String reason,
  }) => _run(
    () => _dataSource.resolveFailedDelivery(
      orderId: orderId,
      captureCommission: captureCommission,
      refundCustomer: refundCustomer,
      reason: reason,
    ),
  );

  @override
  Future<ApiResult<void>> updateComplaint({
    required String id,
    required String status,
  }) => _run(() => _dataSource.updateComplaint(id: id, status: status));

  @override
  Future<ApiResult<void>> setReviewHidden({
    required String id,
    required bool hidden,
  }) => _run(() => _dataSource.setReviewHidden(id: id, hidden: hidden));
}
