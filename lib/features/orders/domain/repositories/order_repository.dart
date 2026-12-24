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
  });

  Future<ApiResult<EndnaOrder>> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    PaymentStatus? paymentStatus,
    String? reason,
  });
}
