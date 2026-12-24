import '../../../../core/error/api_result.dart';
import '../../../../core/data/supabase_helpers.dart';
import '../../domain/entities/catalog_entities.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../datasources/catalog_datasource.dart';

class CatalogRepositoryImpl implements CatalogRepository {
  const CatalogRepositoryImpl(this._dataSource);

  final CatalogDataSource _dataSource;

  @override
  Future<ApiResult<Catalog>> getCatalog() async {
    try {
      return ApiSuccess(await _dataSource.fetchCatalog());
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> setRestaurantOpen({
    required String restaurantId,
    required bool isOpen,
  }) async {
    try {
      await _dataSource.setRestaurantOpen(
        restaurantId: restaurantId,
        isOpen: isOpen,
      );
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> setMenuItemAvailability({
    required String menuItemId,
    required bool isAvailable,
  }) async {
    try {
      await _dataSource.setMenuItemAvailability(
        menuItemId: menuItemId,
        isAvailable: isAvailable,
      );
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> saveMenuItem({
    String? id,
    required String restaurantId,
    required String categoryName,
    required String name,
    required String description,
    required int pricePiasters,
    required bool isAvailable,
  }) async {
    try {
      await _dataSource.saveMenuItem(
        id: id,
        restaurantId: restaurantId,
        categoryName: categoryName,
        name: name,
        description: description,
        pricePiasters: pricePiasters,
        isAvailable: isAvailable,
      );
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> deleteMenuItem(String id) async {
    try {
      await _dataSource.deleteMenuItem(id);
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }
}
