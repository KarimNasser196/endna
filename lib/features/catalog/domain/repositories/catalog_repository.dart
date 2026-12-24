import '../../../../core/error/api_result.dart';
import '../entities/catalog_entities.dart';

abstract interface class CatalogRepository {
  Future<ApiResult<Catalog>> getCatalog();
  Future<ApiResult<void>> setRestaurantOpen({
    required String restaurantId,
    required bool isOpen,
  });
  Future<ApiResult<void>> setMenuItemAvailability({
    required String menuItemId,
    required bool isAvailable,
  });

  Future<ApiResult<void>> saveMenuItem({
    String? id,
    required String restaurantId,
    required String categoryName,
    required String name,
    required String description,
    required int pricePiasters,
    required bool isAvailable,
  });
  Future<ApiResult<void>> deleteMenuItem(String id);
}
