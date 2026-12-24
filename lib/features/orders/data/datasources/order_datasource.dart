import '../../domain/entities/order_entities.dart';

abstract interface class OrderDataSource {
  Future<List<EndnaOrder>> fetchOrders();
  Future<EndnaOrder> createOrder(CreateOrderParams params);

  Future<EndnaOrder> submitWalletPayment({
    required String orderId,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
    String? receiptSha256,
  });

  Future<EndnaOrder> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    PaymentStatus? paymentStatus,
    String? reason,
  });

  Future<void> confirmRefund({required String orderId, required bool received});
  Future<void> markRefundSent({
    required String orderId,
    required String refundReference,
  });
  Future<void> createReview({
    required String orderId,
    required int rating,
    required String comment,
  });
  Future<void> createComplaint({
    required String? orderId,
    required String? restaurantId,
    required String subject,
    required String details,
  });

  Future<void> resolveUnverifiedPayment({
    required String orderId,
    required bool received,
  });
}
