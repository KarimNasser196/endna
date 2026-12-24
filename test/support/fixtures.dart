import 'package:endna/core/error/failure.dart';
import 'package:endna/features/catalog/domain/entities/catalog_entities.dart';
import 'package:endna/features/orders/data/datasources/order_datasource.dart';
import 'package:endna/features/orders/domain/entities/order_entities.dart';

const testRestaurant = Restaurant(
  id: 'restaurant-1',
  name: 'مطعم الاختبار',
  description: 'وصف',
  category: 'مشويات',
  rating: 4.8,
  ratingCount: 10,
  deliveryFeePiasters: 2000,
  minimumOrderPiasters: 10000,
  estimatedMinutes: '30-45 دقيقة',
  isOpen: true,
  walletProvider: WalletProvider.vodafoneCash,
  walletNumber: '01000000002',
  walletAccountName: 'صاحب المطعم',
  phone: '01000000002',
);

const otherTestRestaurant = Restaurant(
  id: 'restaurant-2',
  name: 'مطعم تاني',
  description: 'وصف',
  category: 'بيتزا',
  rating: 4.5,
  ratingCount: 5,
  deliveryFeePiasters: 1500,
  minimumOrderPiasters: 5000,
  estimatedMinutes: '25-40 دقيقة',
  isOpen: true,
  walletProvider: WalletProvider.orangeCash,
  walletNumber: '01200000002',
  walletAccountName: 'صاحب المطعم التاني',
  phone: '01200000002',
);

const testMenuItems = [
  MenuItem(
    id: 'item-1',
    restaurantId: 'restaurant-1',
    category: 'مشويات',
    name: 'وجبة مشويات',
    description: 'وصف',
    pricePiasters: 18000,
  ),
  MenuItem(
    id: 'item-2',
    restaurantId: 'restaurant-2',
    category: 'بيتزا',
    name: 'بيتزا',
    description: 'وصف',
    pricePiasters: 12000,
  ),
  MenuItem(
    id: 'item-3',
    restaurantId: 'restaurant-1',
    category: 'إضافات',
    name: 'سلطة',
    description: 'وصف',
    pricePiasters: 3500,
  ),
];

const testCatalog = Catalog(
  restaurants: [testRestaurant, otherTestRestaurant],
  menuItems: testMenuItems,
);

class FakeOrderDataSource implements OrderDataSource {
  final List<EndnaOrder> _orders = [];

  @override
  Future<List<EndnaOrder>> fetchOrders() async => List.unmodifiable(_orders);

  @override
  Future<EndnaOrder> createOrder(CreateOrderParams params) async {
    final existing = _orders.where(
      (order) => order.id == params.idempotencyKey,
    );
    if (existing.isNotEmpty) return existing.first;

    final restaurant = params.cart.restaurant!;
    if (params.cart.subtotalPiasters < restaurant.minimumOrderPiasters) {
      throw const ValidationFailure(
        'لسه ما وصلتش للحد الأدنى للطلب.',
        code: 'minimum_order_not_met',
      );
    }

    final order = EndnaOrder(
      id: params.idempotencyKey,
      orderNumber: '${1001 + _orders.length}',
      restaurant: restaurant,
      items: params.cart.items,
      customerName: params.customerName,
      customerPhone: params.customerPhone,
      address: params.address,
      landmark: params.landmark,
      status: OrderStatus.pending,
      paymentMethod: params.paymentMethod,
      paymentStatus: params.paymentMethod == PaymentMethod.wallet
          ? PaymentStatus.awaitingPayment
          : PaymentStatus.cashOnDelivery,
      subtotalPiasters: params.cart.subtotalPiasters,
      deliveryFeePiasters: params.cart.deliveryFeePiasters,
      totalPiasters: params.cart.totalPiasters,
      commissionPiasters: (params.cart.subtotalPiasters * 500 + 5000) ~/ 10000,
      createdAt: DateTime(2026, 12, 21),
    );
    _orders.add(order);
    return order;
  }

  @override
  Future<EndnaOrder> submitWalletPayment({
    required String orderId,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
    String? receiptSha256,
  }) async {
    final order = _orders.firstWhere((item) => item.id == orderId);
    return order.copyWith(
      paymentStatus: PaymentStatus.paymentSubmitted,
      senderWalletNumber: senderWalletNumber,
      transactionReference: transactionReference,
    );
  }

  @override
  Future<EndnaOrder> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    PaymentStatus? paymentStatus,
    String? reason,
  }) async {
    final order = _orders.firstWhere((item) => item.id == orderId);
    return order.copyWith(status: status, paymentStatus: paymentStatus);
  }

  @override
  Future<void> confirmRefund({
    required String orderId,
    required bool received,
  }) async {}

  @override
  Future<void> markRefundSent({
    required String orderId,
    required String refundReference,
  }) async {}

  @override
  Future<void> createReview({
    required String orderId,
    required int rating,
    required String comment,
  }) async {}

  @override
  Future<void> createComplaint({
    required String? orderId,
    required String? restaurantId,
    required String subject,
    required String details,
  }) async {}

  @override
  Future<void> resolveUnverifiedPayment({
    required String orderId,
    required bool received,
  }) async {}
}
