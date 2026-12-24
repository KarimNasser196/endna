import '../../../../core/error/api_result.dart';
import '../entities/order_entities.dart';
import '../repositories/order_repository.dart';

class GetOrders {
  const GetOrders(this._repository);
  final OrderRepository _repository;

  Future<ApiResult<List<EndnaOrder>>> call() => _repository.getOrders();
}

class CreateOrder {
  const CreateOrder(this._repository);
  final OrderRepository _repository;

  Future<ApiResult<EndnaOrder>> call(CreateOrderParams params) {
    return _repository.createOrder(params);
  }
}

class SubmitWalletPayment {
  const SubmitWalletPayment(this._repository);
  final OrderRepository _repository;

  Future<ApiResult<EndnaOrder>> call({
    required String orderId,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
  }) {
    return _repository.submitWalletPayment(
      orderId: orderId,
      senderWalletNumber: senderWalletNumber,
      transactionReference: transactionReference,
      receiptPath: receiptPath,
    );
  }
}

class UpdateOrderStatus {
  const UpdateOrderStatus(this._repository);
  final OrderRepository _repository;

  Future<ApiResult<EndnaOrder>> call({
    required String orderId,
    required OrderStatus status,
    PaymentStatus? paymentStatus,
    String? reason,
  }) {
    return _repository.updateOrderStatus(
      orderId: orderId,
      status: status,
      paymentStatus: paymentStatus,
      reason: reason,
    );
  }
}
