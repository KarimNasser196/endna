import '../../../../core/error/api_result.dart';
import '../entities/catalog_entities.dart';
import '../repositories/catalog_repository.dart';

class GetCatalog {
  const GetCatalog(this._repository);

  final CatalogRepository _repository;

  Future<ApiResult<Catalog>> call() => _repository.getCatalog();
}

class SetRestaurantOpen {
  const SetRestaurantOpen(this._repository);
  final CatalogRepository _repository;

  Future<ApiResult<void>> call({
    required String restaurantId,
    required bool isOpen,
  }) =>
      _repository.setRestaurantOpen(restaurantId: restaurantId, isOpen: isOpen);
}

class SetMenuItemAvailability {
  const SetMenuItemAvailability(this._repository);
  final CatalogRepository _repository;

  Future<ApiResult<void>> call({
    required String menuItemId,
    required bool isAvailable,
  }) => _repository.setMenuItemAvailability(
    menuItemId: menuItemId,
    isAvailable: isAvailable,
  );
}

class SaveMenuItem {
  const SaveMenuItem(this._repository);
  final CatalogRepository _repository;
  Future<ApiResult<void>> call({
    String? id,
    required String restaurantId,
    required String categoryName,
    required String name,
    required String description,
    required int pricePiasters,
    required bool isAvailable,
  }) => _repository.saveMenuItem(
    id: id,
    restaurantId: restaurantId,
    categoryName: categoryName,
    name: name,
    description: description,
    pricePiasters: pricePiasters,
    isAvailable: isAvailable,
  );
}

class DeleteMenuItem {
  const DeleteMenuItem(this._repository);
  final CatalogRepository _repository;
  Future<ApiResult<void>> call(String id) => _repository.deleteMenuItem(id);
}
