import '../../../../core/error/api_result.dart';
import '../../../../core/data/supabase_helpers.dart';
import '../../domain/entities/order_entities.dart';
import '../../domain/repositories/order_repository.dart';
import '../datasources/order_datasource.dart';

class OrderRepositoryImpl implements OrderRepository {
  const OrderRepositoryImpl(this._dataSource);

  final OrderDataSource _dataSource;

  @override
  Future<ApiResult<List<EndnaOrder>>> getOrders() async {
    try {
      return ApiSuccess(await _dataSource.fetchOrders());
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<EndnaOrder>> createOrder(CreateOrderParams params) async {
    try {
      return ApiSuccess(await _dataSource.createOrder(params));
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<EndnaOrder>> submitWalletPayment({
    required String orderId,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
    String? receiptSha256,
  }) async {
    try {
      return ApiSuccess(
        await _dataSource.submitWalletPayment(
          orderId: orderId,
          senderWalletNumber: senderWalletNumber,
          transactionReference: transactionReference,
          receiptPath: receiptPath,
          receiptSha256: receiptSha256,
        ),
      );
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<EndnaOrder>> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    PaymentStatus? paymentStatus,
    String? reason,
  }) async {
    try {
      return ApiSuccess(
        await _dataSource.updateOrderStatus(
          orderId: orderId,
          status: status,
          paymentStatus: paymentStatus,
          reason: reason,
        ),
      );
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  Future<ApiResult<void>> _run(Future<void> Function() action) async {
    try {
      await action();
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> confirmRefund({
    required String orderId,
    required bool received,
  }) => _run(
    () => _dataSource.confirmRefund(orderId: orderId, received: received),
  );

  @override
  Future<ApiResult<void>> markRefundSent({
    required String orderId,
    required String refundReference,
  }) => _run(
    () => _dataSource.markRefundSent(
      orderId: orderId,
      refundReference: refundReference,
    ),
  );

  @override
  Future<ApiResult<void>> createReview({
    required String orderId,
    required int rating,
    required String comment,
  }) => _run(
    () => _dataSource.createReview(
      orderId: orderId,
      rating: rating,
      comment: comment,
    ),
  );

  @override
  Future<ApiResult<void>> createComplaint({
    required String? orderId,
    required String? restaurantId,
    required String subject,
    required String details,
  }) => _run(
    () => _dataSource.createComplaint(
      orderId: orderId,
      restaurantId: restaurantId,
      subject: subject,
      details: details,
    ),
  );

  @override
  Future<ApiResult<void>> resolveUnverifiedPayment({
    required String orderId,
    required bool received,
  }) => _run(
    () => _dataSource.resolveUnverifiedPayment(
      orderId: orderId,
      received: received,
    ),
  );
}
