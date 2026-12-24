import 'package:equatable/equatable.dart';

enum WalletProvider {
  vodafoneCash('فودافون كاش'),
  orangeCash('أورنج كاش'),
  eAndMoney('e& money'),
  wePay('WE Pay');

  const WalletProvider(this.label);
  final String label;
}

class Restaurant extends Equatable {
  const Restaurant({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.rating,
    required this.ratingCount,
    required this.deliveryFeePiasters,
    required this.minimumOrderPiasters,
    required this.estimatedMinutes,
    required this.isOpen,
    required this.walletProvider,
    required this.walletNumber,
    required this.walletAccountName,
    this.phone = '',
    this.status = 'approved',
    this.commissionRateBps = 500,
    this.offerLabel,
    this.openingLabel,
    this.imageUrl,
  });

  final String id;
  final String name;
  final String description;
  final String category;
  final double rating;
  final int ratingCount;
  final int deliveryFeePiasters;
  final int minimumOrderPiasters;
  final String estimatedMinutes;
  final bool isOpen;
  final WalletProvider walletProvider;
  final String walletNumber;
  final String walletAccountName;
  final String phone;
  final String status;
  final int commissionRateBps;
  final String? offerLabel;
  final String? openingLabel;
  final String? imageUrl;

  @override
  List<Object?> get props => [id, name, isOpen, deliveryFeePiasters, status];

  bool get isApproved => status == 'approved';
}

class MenuItem extends Equatable {
  const MenuItem({
    required this.id,
    required this.restaurantId,
    required this.category,
    required this.name,
    required this.description,
    required this.pricePiasters,
    this.discountPricePiasters,
    this.isAvailable = true,
    this.imageUrl,
  });

  final String id;
  final String restaurantId;
  final String category;
  final String name;
  final String description;
  final int pricePiasters;
  final int? discountPricePiasters;
  final bool isAvailable;
  final String? imageUrl;

  int get effectivePricePiasters => discountPricePiasters ?? pricePiasters;

  MenuItem copyWith({bool? isAvailable, int? pricePiasters}) {
    return MenuItem(
      id: id,
      restaurantId: restaurantId,
      category: category,
      name: name,
      description: description,
      pricePiasters: pricePiasters ?? this.pricePiasters,
      discountPricePiasters: discountPricePiasters,
      isAvailable: isAvailable ?? this.isAvailable,
      imageUrl: imageUrl,
    );
  }

  @override
  List<Object?> get props => [id, effectivePricePiasters, isAvailable];
}

class RestaurantReview extends Equatable {
  const RestaurantReview({
    required this.id,
    required this.restaurantId,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String id;
  final String restaurantId;
  final int rating;
  final String comment;
  final DateTime createdAt;

  @override
  List<Object?> get props => [id, rating, comment];
}

class Catalog extends Equatable {
  const Catalog({
    required this.restaurants,
    required this.menuItems,
    this.reviews = const [],
  });

  final List<Restaurant> restaurants;
  final List<MenuItem> menuItems;
  final List<RestaurantReview> reviews;

  List<RestaurantReview> reviewsFor(String restaurantId) {
    return reviews
        .where((review) => review.restaurantId == restaurantId)
        .toList();
  }

  List<MenuItem> menuFor(String restaurantId) {
    return menuItems
        .where((item) => item.restaurantId == restaurantId)
        .toList();
  }

  @override
  List<Object?> get props => [restaurants, menuItems, reviews];
}
