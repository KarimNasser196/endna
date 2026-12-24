import '../../domain/entities/order_entities.dart';

abstract interface class OrderDataSource {
  Future<List<EndnaOrder>> fetchOrders();
  Future<EndnaOrder> createOrder(CreateOrderParams params);

  Future<EndnaOrder> submitWalletPayment({
    required String orderId,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
  });

  Future<EndnaOrder> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    PaymentStatus? paymentStatus,
    String? reason,
  });
}
