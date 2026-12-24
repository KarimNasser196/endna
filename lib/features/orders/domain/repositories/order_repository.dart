import '../../../../core/error/api_result.dart';
import '../entities/order_entities.dart';

abstract interface class OrderRepository {
  Future<ApiResult<List<EndnaOrder>>> getOrders();
  Future<ApiResult<EndnaOrder>> createOrder(CreateOrderParams params);

  Future<ApiResult<EndnaOrder>> submitWalletPayment({
    required String orderId,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
    String? receiptSha256,
  });

  Future<ApiResult<EndnaOrder>> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    PaymentStatus? paymentStatus,
    String? reason,
  });

  Future<ApiResult<void>> confirmRefund({
    required String orderId,
    required bool received,
  });
  Future<ApiResult<void>> markRefundSent({
    required String orderId,
    required String refundReference,
  });
  Future<ApiResult<void>> createReview({
    required String orderId,
    required int rating,
    required String comment,
  });
  Future<ApiResult<void>> createComplaint({
    required String? orderId,
    required String? restaurantId,
    required String subject,
    required String details,
  });

  Future<ApiResult<void>> resolveUnverifiedPayment({
    required String orderId,
    required bool received,
  });
}
