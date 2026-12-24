import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../catalog/domain/entities/catalog_entities.dart';
import '../../domain/entities/cart.dart';
import '../../domain/usecases/cart_usecases.dart';

class CartCubit extends Cubit<Cart> {
  CartCubit({
    required this._addItemToCart,
    required this._replaceCart,
    required this._changeCartQuantity,
  }) : super(const Cart());

  final AddItemToCart _addItemToCart;
  final ReplaceCart _replaceCart;
  final ChangeCartQuantity _changeCartQuantity;

  /// Returns the current restaurant when the cart belongs to another one.
  Restaurant? addItem(Restaurant restaurant, MenuItem item) {
    final outcome = _addItemToCart(
      cart: state,
      restaurant: restaurant,
      item: item,
    );
    return switch (outcome) {
      CartUpdated(:final cart) => () {
        emit(cart);
        return null;
      }(),
      CartRestaurantConflict(:final currentRestaurant) => currentRestaurant,
    };
  }

  void replaceCart(Restaurant restaurant, MenuItem item) {
    emit(_replaceCart(restaurant: restaurant, item: item));
  }

  void changeQuantity(String itemId, int delta) {
    emit(_changeCartQuantity(cart: state, itemId: itemId, delta: delta));
  }

  void clear() => emit(const Cart());
}
