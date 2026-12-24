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
    String? receiptSha256,
  }) {
    return _repository.submitWalletPayment(
      orderId: orderId,
      senderWalletNumber: senderWalletNumber,
      transactionReference: transactionReference,
      receiptPath: receiptPath,
      receiptSha256: receiptSha256,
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

class ConfirmRefund {
  const ConfirmRefund(this._repository);
  final OrderRepository _repository;
  Future<ApiResult<void>> call({
    required String orderId,
    required bool received,
  }) => _repository.confirmRefund(orderId: orderId, received: received);
}

class MarkRefundSent {
  const MarkRefundSent(this._repository);
  final OrderRepository _repository;
  Future<ApiResult<void>> call({
    required String orderId,
    required String refundReference,
  }) => _repository.markRefundSent(
    orderId: orderId,
    refundReference: refundReference,
  );
}

class CreateReview {
  const CreateReview(this._repository);
  final OrderRepository _repository;
  Future<ApiResult<void>> call({
    required String orderId,
    required int rating,
    required String comment,
  }) => _repository.createReview(
    orderId: orderId,
    rating: rating,
    comment: comment,
  );
}

class CreateComplaint {
  const CreateComplaint(this._repository);
  final OrderRepository _repository;
  Future<ApiResult<void>> call({
    required String? orderId,
    required String? restaurantId,
    required String subject,
    required String details,
  }) => _repository.createComplaint(
    orderId: orderId,
    restaurantId: restaurantId,
    subject: subject,
    details: details,
  );
}

class ResolveUnverifiedPayment {
  const ResolveUnverifiedPayment(this._repository);
  final OrderRepository _repository;
  Future<ApiResult<void>> call({
    required String orderId,
    required bool received,
  }) => _repository.resolveUnverifiedPayment(
    orderId: orderId,
    received: received,
  );
}
