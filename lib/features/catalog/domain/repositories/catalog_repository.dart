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
}
