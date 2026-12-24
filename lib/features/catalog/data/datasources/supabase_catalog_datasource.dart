import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/supabase_helpers.dart';
import '../../domain/entities/catalog_entities.dart';
import '../models/catalog_mapper.dart';
import 'catalog_datasource.dart';

class SupabaseCatalogDataSource implements CatalogDataSource {
  const SupabaseCatalogDataSource(this._client);

  final SupabaseClient _client;

  @override
  Future<Catalog> fetchCatalog() async {
    final results = await Future.wait<dynamic>([
      _client.from('restaurants').select().order('created_at'),
      _client
          .from('restaurant_payment_methods')
          .select()
          .eq('is_active', true)
          .order('is_primary', ascending: false),
      _client.from('menu_categories').select().eq('is_active', true),
      _client.from('menu_items').select().order('sort_order'),
      _client.from('offers').select().eq('status', 'approved'),
      _client.from('restaurant_ratings').select(),
      _client
          .from('reviews')
          .select()
          .eq('is_hidden', false)
          .order('created_at', ascending: false)
          .limit(100),
    ]);

    final restaurantRows = rowList(results[0]);
    final paymentRows = rowList(results[1]);
    final categoryRows = rowList(results[2]);
    final menuRows = rowList(results[3]);
    final offerRows = rowList(results[4]);
    final ratingRows = rowList(results[5]);
    final reviewRows = rowList(results[6]);

    final paymentByRestaurant = <String, SupabaseRow>{};
    for (final row in paymentRows) {
      paymentByRestaurant.putIfAbsent(
        rowString(row, 'restaurant_id'),
        () => row,
      );
    }

    final ratingByRestaurant = {
      for (final row in ratingRows) rowString(row, 'restaurant_id'): row,
    };

    final now = DateTime.now().toUtc();
    final offerByRestaurant = <String, String>{};
    for (final row in offerRows) {
      final startsAt = DateTime.tryParse(rowString(row, 'starts_at'));
      final endsAt = DateTime.tryParse(rowString(row, 'ends_at'));
      if ((startsAt == null || !startsAt.toUtc().isAfter(now)) &&
          (endsAt == null || endsAt.toUtc().isAfter(now))) {
        offerByRestaurant.putIfAbsent(
          rowString(row, 'restaurant_id'),
          () => rowString(row, 'title'),
        );
      }
    }

    final categoryNames = {
      for (final row in categoryRows)
        rowString(row, 'id'): rowString(row, 'name', 'المنيو'),
    };

    return Catalog(
      restaurants: [
        for (final row in restaurantRows)
          restaurantFromRow(
            _client,
            row,
            paymentMethod: paymentByRestaurant[rowString(row, 'id')],
            rating: ratingByRestaurant[rowString(row, 'id')],
            offerLabel: offerByRestaurant[rowString(row, 'id')],
          ),
      ],
      reviews: [
        for (final row in reviewRows)
          RestaurantReview(
            id: rowString(row, 'id'),
            restaurantId: rowString(row, 'restaurant_id'),
            rating: rowInt(row, 'rating'),
            comment: rowString(row, 'comment'),
            createdAt:
                DateTime.tryParse(rowString(row, 'created_at')) ??
                DateTime.now(),
          ),
      ],
      menuItems: [
        for (final row in menuRows)
          menuItemFromRow(
            _client,
            row,
            categoryName:
                categoryNames[rowString(row, 'category_id')] ?? 'المنيو',
          ),
      ],
    );
  }

  @override
  Future<void> setRestaurantOpen({
    required String restaurantId,
    required bool isOpen,
  }) async {
    await _client
        .from('restaurants')
        .update({'is_open': isOpen})
        .eq('id', restaurantId);
  }

  @override
  Future<void> setMenuItemAvailability({
    required String menuItemId,
    required bool isAvailable,
  }) async {
    await _client
        .from('menu_items')
        .update({'is_available': isAvailable})
        .eq('id', menuItemId);
  }

  @override
  Future<void> saveMenuItem({
    String? id,
    required String restaurantId,
    required String categoryName,
    required String name,
    required String description,
    required int pricePiasters,
    required bool isAvailable,
  }) async {
    var category = await _client
        .from('menu_categories')
        .select('id')
        .eq('restaurant_id', restaurantId)
        .eq('name', categoryName.trim())
        .maybeSingle();
    category ??= await _client
        .from('menu_categories')
        .insert({
          'restaurant_id': restaurantId,
          'name': categoryName.trim(),
          'is_active': true,
        })
        .select('id')
        .single();
    final values = {
      'restaurant_id': restaurantId,
      'category_id': category['id'],
      'name': name.trim(),
      'description': description.trim(),
      'price_piasters': pricePiasters,
      'is_available': isAvailable,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (id == null) {
      await _client.from('menu_items').insert(values);
    } else {
      await _client
          .from('menu_items')
          .update(values)
          .eq('id', id)
          .eq('restaurant_id', restaurantId);
    }
  }

  @override
  Future<void> deleteMenuItem(String id) async {
    await _client.from('menu_items').delete().eq('id', id);
  }
}
