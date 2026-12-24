import '../../../catalog/domain/entities/catalog_entities.dart';
import '../entities/cart.dart';

sealed class AddToCartOutcome {
  const AddToCartOutcome();
}

final class CartUpdated extends AddToCartOutcome {
  const CartUpdated(this.cart);
  final Cart cart;
}

final class CartRestaurantConflict extends AddToCartOutcome {
  const CartRestaurantConflict(this.currentRestaurant);
  final Restaurant currentRestaurant;
}

class AddItemToCart {
  const AddItemToCart();

  AddToCartOutcome call({
    required Cart cart,
    required Restaurant restaurant,
    required MenuItem item,
  }) {
    if (cart.restaurant != null && cart.restaurant!.id != restaurant.id) {
      return CartRestaurantConflict(cart.restaurant!);
    }

    final items = [...cart.items];
    final index = items.indexWhere((cartItem) => cartItem.item.id == item.id);
    if (index == -1) {
      items.add(CartItem(item: item, quantity: 1));
    } else {
      items[index] = items[index].copyWith(quantity: items[index].quantity + 1);
    }
    return CartUpdated(Cart(restaurant: restaurant, items: items));
  }
}

class ReplaceCart {
  const ReplaceCart();

  Cart call({required Restaurant restaurant, required MenuItem item}) {
    return Cart(
      restaurant: restaurant,
      items: [CartItem(item: item, quantity: 1)],
    );
  }
}

class ChangeCartQuantity {
  const ChangeCartQuantity();

  Cart call({required Cart cart, required String itemId, required int delta}) {
    final items = <CartItem>[];
    for (final cartItem in cart.items) {
      if (cartItem.item.id != itemId) {
        items.add(cartItem);
        continue;
      }
      final quantity = cartItem.quantity + delta;
      if (quantity > 0) {
        items.add(cartItem.copyWith(quantity: quantity));
      }
    }
    return items.isEmpty ? const Cart() : cart.copyWith(items: items);
  }
}
