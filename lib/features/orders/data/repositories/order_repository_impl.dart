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
  }) async {
    try {
      return ApiSuccess(
        await _dataSource.submitWalletPayment(
          orderId: orderId,
          senderWalletNumber: senderWalletNumber,
          transactionReference: transactionReference,
          receiptPath: receiptPath,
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
}
