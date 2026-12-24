import 'package:endna/core/error/api_result.dart';
import 'package:endna/features/cart/domain/entities/cart.dart';

import '../../support/fixtures.dart';

import 'package:endna/features/orders/data/repositories/order_repository_impl.dart';
import 'package:endna/features/orders/domain/entities/order_entities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late OrderRepositoryImpl repository;

  setUp(() {
    repository = OrderRepositoryImpl(FakeOrderDataSource());
  });

  test('creates wallet order awaiting payment with commission', () async {
    final catalog = testCatalog;
    final restaurant = catalog.restaurants.first;
    final cart = Cart(
      restaurant: restaurant,
      items: [
        CartItem(item: catalog.menuItems[0], quantity: 1),
        CartItem(item: catalog.menuItems[2], quantity: 1),
      ],
    );

    final result = await repository.createOrder(
      CreateOrderParams(
        cart: cart,
        customerName: 'أحمد محمد',
        customerPhone: '01001234567',
        address: 'شارع المدرسة',
        paymentMethod: PaymentMethod.wallet,
        idempotencyKey: 'test-order-1',
      ),
    );

    expect(result, isA<ApiSuccess<EndnaOrder>>());
    final order = result.dataOrNull!;
    expect(order.paymentStatus, PaymentStatus.awaitingPayment);
    expect(order.subtotalPiasters, 21500);
    expect(order.totalPiasters, 23500);
    expect(order.commissionPiasters, 1075);
  });

  test('returns same order for repeated idempotency key', () async {
    final catalog = testCatalog;
    final restaurant = catalog.restaurants.first;
    final params = CreateOrderParams(
      cart: Cart(
        restaurant: restaurant,
        items: [CartItem(item: catalog.menuItems[0], quantity: 1)],
      ),
      customerName: 'أحمد محمد',
      customerPhone: '01001234567',
      address: 'شارع المدرسة',
      paymentMethod: PaymentMethod.cash,
      idempotencyKey: 'same-key',
    );

    final first = await repository.createOrder(params);
    final second = await repository.createOrder(params);

    expect(first.dataOrNull!.id, second.dataOrNull!.id);
    expect(first.dataOrNull!.orderNumber, second.dataOrNull!.orderNumber);
  });

  test('maps minimum order validation to failure', () async {
    final catalog = testCatalog;
    final restaurant = catalog.restaurants.first;

    final result = await repository.createOrder(
      CreateOrderParams(
        cart: Cart(
          restaurant: restaurant,
          items: [CartItem(item: catalog.menuItems[2], quantity: 1)],
        ),
        customerName: 'أحمد محمد',
        customerPhone: '01001234567',
        address: 'شارع المدرسة',
        paymentMethod: PaymentMethod.cash,
        idempotencyKey: 'below-minimum',
      ),
    );

    expect(result, isA<ApiFailure<EndnaOrder>>());
    expect(result.failureOrNull!.code, 'minimum_order_not_met');
  });
}
