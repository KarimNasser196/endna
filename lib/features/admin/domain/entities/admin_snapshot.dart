import 'package:equatable/equatable.dart';

import '../../../catalog/domain/entities/catalog_entities.dart';
import '../../../commission_wallet/domain/entities/commission_wallet.dart';
import '../../../orders/domain/entities/order_entities.dart';
import 'admin_operations.dart';

class AdminSnapshot extends Equatable {
  const AdminSnapshot({
    required this.catalog,
    required this.orders,
    required this.wallet,
    this.operations = const AdminOperations(),
  });

  final Catalog catalog;
  final List<EndnaOrder> orders;
  final CommissionWallet wallet;
  final AdminOperations operations;

  int get activeOrders => orders
      .where(
        (order) =>
            order.status != OrderStatus.delivered &&
            order.status != OrderStatus.cancelled &&
            order.status != OrderStatus.rejected,
      )
      .length;

  int get salesPiasters => orders
      .where((order) => order.status == OrderStatus.delivered)
      .fold(0, (sum, order) => sum + order.totalPiasters);

  int get commissionPiasters => orders
      .where((order) => order.status == OrderStatus.delivered)
      .fold(0, (sum, order) => sum + order.commissionPiasters);

  int get pendingPayments => orders
      .where((order) => order.paymentStatus == PaymentStatus.paymentSubmitted)
      .length;

  int get pendingRefunds => orders
      .where((order) => order.paymentStatus == PaymentStatus.refundPending)
      .length;

  @override
  List<Object?> get props => [catalog, orders, wallet, operations];
}
