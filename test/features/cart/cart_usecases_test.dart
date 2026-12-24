import 'package:endna/features/cart/domain/entities/cart.dart';
import 'package:endna/features/cart/domain/usecases/cart_usecases.dart';

import '../../support/fixtures.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = testCatalog;
  final restaurant = catalog.restaurants.first;
  final item = catalog.menuItems.first;

  group('AddItemToCart', () {
    test('adds an item and calculates totals', () {
      final outcome = const AddItemToCart()(
        cart: const Cart(),
        restaurant: restaurant,
        item: item,
      );

      expect(outcome, isA<CartUpdated>());
      final cart = (outcome as CartUpdated).cart;
      expect(cart.itemCount, 1);
      expect(cart.subtotalPiasters, item.effectivePricePiasters);
      expect(
        cart.totalPiasters,
        item.effectivePricePiasters + restaurant.deliveryFeePiasters,
      );
    });

    test('returns conflict for another restaurant', () {
      final first = const AddItemToCart()(
        cart: const Cart(),
        restaurant: restaurant,
        item: item,
      ) as CartUpdated;
      final otherRestaurant = catalog.restaurants[1];
      final otherItem = catalog.menuFor(otherRestaurant.id).first;

      final outcome = const AddItemToCart()(
        cart: first.cart,
        restaurant: otherRestaurant,
        item: otherItem,
      );

      expect(outcome, isA<CartRestaurantConflict>());
    });
  });

  group('ChangeCartQuantity', () {
    test('removes item when quantity reaches zero', () {
      final cart = Cart(
        restaurant: restaurant,
        items: [CartItem(item: item, quantity: 1)],
      );

      final updated = const ChangeCartQuantity()(
        cart: cart,
        itemId: item.id,
        delta: -1,
      );

      expect(updated.isEmpty, isTrue);
      expect(updated.restaurant, isNull);
    });
  });
}
