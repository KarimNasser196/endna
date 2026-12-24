import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/order_entities.dart';
import '../../domain/usecases/order_usecases.dart';

sealed class OrdersState {
  const OrdersState();
}

final class OrdersInitial extends OrdersState {
  const OrdersInitial();
}

final class OrdersLoading extends OrdersState {
  const OrdersLoading();
}

final class OrdersLoaded extends OrdersState {
  const OrdersLoaded(this.orders);
  final List<EndnaOrder> orders;
}

final class OrdersEmpty extends OrdersState {
  const OrdersEmpty();
}

final class OrdersError extends OrdersState {
  const OrdersError(this.failure);
  final Failure failure;
}

class OrdersCubit extends Cubit<OrdersState> {
  OrdersCubit({
    required this._getOrders,
    required this._createOrder,
    required this._submitWalletPayment,
    required this._updateOrderStatus,
  }) : super(const OrdersInitial());

  final GetOrders _getOrders;
  final CreateOrder _createOrder;
  final SubmitWalletPayment _submitWalletPayment;
  final UpdateOrderStatus _updateOrderStatus;

  Future<void> load({bool silent = false}) async {
    if (!silent) emit(const OrdersLoading());
    final result = await _getOrders();
    result.fold(
      onSuccess: (orders) {
        if (orders.isEmpty) {
          emit(const OrdersEmpty());
        } else {
          emit(OrdersLoaded(orders));
        }
      },
      onFailure: (failure) {
        if (!silent || state is OrdersInitial) {
          emit(OrdersError(failure));
        }
      },
    );
  }

  Future<EndnaOrder?> create(CreateOrderParams params) async {
    final result = await _createOrder(params);
    return result.fold(
      onSuccess: (order) {
        final current = state;
        if (current is OrdersLoaded) {
          emit(OrdersLoaded([order, ...current.orders]));
        } else {
          emit(OrdersLoaded([order]));
        }
        return order;
      },
      onFailure: (failure) {
        emit(OrdersError(failure));
        return null;
      },
    );
  }

  Future<EndnaOrder?> submitPayment({
    required String orderId,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
  }) async {
    final result = await _submitWalletPayment(
      orderId: orderId,
      senderWalletNumber: senderWalletNumber,
      transactionReference: transactionReference,
      receiptPath: receiptPath,
    );
    return result.fold(
      onSuccess: (order) {
        _replace(order);
        return order;
      },
      onFailure: (failure) {
        emit(OrdersError(failure));
        return null;
      },
    );
  }

  Future<EndnaOrder?> updateStatus({
    required String orderId,
    required OrderStatus status,
    PaymentStatus? paymentStatus,
    String? reason,
  }) async {
    final result = await _updateOrderStatus(
      orderId: orderId,
      status: status,
      paymentStatus: paymentStatus,
      reason: reason,
    );
    return result.fold(
      onSuccess: (order) {
        _replace(order);
        return order;
      },
      onFailure: (failure) {
        emit(OrdersError(failure));
        return null;
      },
    );
  }

  void _replace(EndnaOrder updated) {
    final current = state;
    if (current is! OrdersLoaded) {
      emit(OrdersLoaded([updated]));
      return;
    }
    emit(
      OrdersLoaded([
        for (final order in current.orders)
          if (order.id == updated.id) updated else order,
      ]),
    );
  }
}
