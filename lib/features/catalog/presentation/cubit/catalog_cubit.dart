import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/catalog_entities.dart';
import '../../domain/usecases/get_catalog.dart';

sealed class CatalogState {
  const CatalogState();
}

final class CatalogInitial extends CatalogState {
  const CatalogInitial();
}

final class CatalogLoading extends CatalogState {
  const CatalogLoading();
}

final class CatalogLoaded extends CatalogState {
  const CatalogLoaded(this.catalog);
  final Catalog catalog;
}

final class CatalogEmpty extends CatalogState {
  const CatalogEmpty();
}

final class CatalogError extends CatalogState {
  const CatalogError(this.failure);
  final Failure failure;
}

class CatalogCubit extends Cubit<CatalogState> {
  CatalogCubit({
    required this._getCatalog,
    required this._setRestaurantOpen,
    required this._setMenuItemAvailability,
    required this._saveMenuItem,
    required this._deleteMenuItem,
  }) : super(const CatalogInitial());

  final GetCatalog _getCatalog;
  final SetRestaurantOpen _setRestaurantOpen;
  final SetMenuItemAvailability _setMenuItemAvailability;
  final SaveMenuItem _saveMenuItem;
  final DeleteMenuItem _deleteMenuItem;

  Future<void> load({bool silent = false}) async {
    if (!silent) emit(const CatalogLoading());
    final result = await _getCatalog();
    result.fold(
      onSuccess: (catalog) {
        if (catalog.restaurants.isEmpty) {
          emit(const CatalogEmpty());
        } else {
          emit(CatalogLoaded(catalog));
        }
      },
      onFailure: (failure) {
        if (!silent || state is CatalogInitial) {
          emit(CatalogError(failure));
        }
      },
    );
  }

  Future<bool> setRestaurantOpen({
    required String restaurantId,
    required bool isOpen,
  }) async {
    final result = await _setRestaurantOpen(
      restaurantId: restaurantId,
      isOpen: isOpen,
    );
    if (result.isFailure) {
      emit(CatalogError(result.failureOrNull!));
      return false;
    }
    await load();
    return true;
  }

  Future<bool> setMenuItemAvailability({
    required String menuItemId,
    required bool isAvailable,
  }) async {
    final result = await _setMenuItemAvailability(
      menuItemId: menuItemId,
      isAvailable: isAvailable,
    );
    if (result.isFailure) {
      emit(CatalogError(result.failureOrNull!));
      return false;
    }
    await load();
    return true;
  }

  Future<bool> saveMenuItem({
    String? id,
    required String restaurantId,
    required String categoryName,
    required String name,
    required String description,
    required int pricePiasters,
    required bool isAvailable,
  }) async {
    final result = await _saveMenuItem(
      id: id,
      restaurantId: restaurantId,
      categoryName: categoryName,
      name: name,
      description: description,
      pricePiasters: pricePiasters,
      isAvailable: isAvailable,
    );
    if (result.isFailure) {
      emit(CatalogError(result.failureOrNull!));
      return false;
    }
    await load(silent: true);
    return true;
  }

  Future<bool> deleteMenuItem(String id) async {
    final result = await _deleteMenuItem(id);
    if (result.isFailure) {
      emit(CatalogError(result.failureOrNull!));
      return false;
    }
    await load(silent: true);
    return true;
  }
}
