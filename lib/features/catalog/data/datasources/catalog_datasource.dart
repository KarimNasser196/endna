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
}
