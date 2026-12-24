import 'package:equatable/equatable.dart';

import '../../../catalog/domain/entities/catalog_entities.dart';

class CartItem extends Equatable {
  const CartItem({required this.item, required this.quantity, this.notes});

  final MenuItem item;
  final int quantity;
  final String? notes;

  int get totalPiasters => item.effectivePricePiasters * quantity;

  CartItem copyWith({int? quantity, String? notes}) {
    return CartItem(
      item: item,
      quantity: quantity ?? this.quantity,
      notes: notes ?? this.notes,
    );
  }

  @override
  List<Object?> get props => [item.id, quantity, notes];
}

class Cart extends Equatable {
  const Cart({this.restaurant, this.items = const []});

  final Restaurant? restaurant;
  final List<CartItem> items;

  bool get isEmpty => items.isEmpty;
  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);
  int get subtotalPiasters =>
      items.fold(0, (sum, item) => sum + item.totalPiasters);
  int get deliveryFeePiasters => restaurant?.deliveryFeePiasters ?? 0;
  int get totalPiasters => subtotalPiasters + deliveryFeePiasters;

  int get remainingForMinimum {
    final minimum = restaurant?.minimumOrderPiasters ?? 0;
    final remaining = minimum - subtotalPiasters;
    return remaining > 0 ? remaining : 0;
  }

  bool get meetsMinimum => remainingForMinimum == 0 && items.isNotEmpty;

  Cart copyWith({Restaurant? restaurant, List<CartItem>? items}) {
    return Cart(
      restaurant: restaurant ?? this.restaurant,
      items: items ?? this.items,
    );
  }

  @override
  List<Object?> get props => [restaurant?.id, items];
}
