import '../../domain/entities/catalog_entities.dart';

abstract interface class CatalogDataSource {
  Future<Catalog> fetchCatalog();
  Future<void> setRestaurantOpen({
    required String restaurantId,
    required bool isOpen,
  });
  Future<void> setMenuItemAvailability({
    required String menuItemId,
    required bool isAvailable,
  });

  Future<void> saveMenuItem({
    String? id,
    required String restaurantId,
    required String categoryName,
    required String name,
    required String description,
    required int pricePiasters,
    required bool isAvailable,
  });
  Future<void> deleteMenuItem(String id);
}
