import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/supabase_helpers.dart';
import '../../domain/entities/catalog_entities.dart';

WalletProvider walletProviderFromDatabase(String? value) => switch (value) {
  'orange_cash' => WalletProvider.orangeCash,
  'e_and_money' => WalletProvider.eAndMoney,
  'we_pay' => WalletProvider.wePay,
  _ => WalletProvider.vodafoneCash,
};

Restaurant restaurantFromRow(
  SupabaseClient client,
  SupabaseRow row, {
  SupabaseRow? paymentMethod,
  SupabaseRow? rating,
  String? offerLabel,
}) {
  final imagePath = rowNullableString(row, 'image_path');
  final opening = rowNullableString(row, 'opening_time');
  final closing = rowNullableString(row, 'closing_time');
  return Restaurant(
    id: rowString(row, 'id'),
    name: rowString(row, 'name'),
    description: rowString(row, 'description'),
    category: rowString(row, 'category', 'مطعم'),
    rating: rating == null ? 0 : rowDouble(rating, 'average_rating'),
    ratingCount: rating == null ? 0 : rowInt(rating, 'rating_count'),
    deliveryFeePiasters: rowInt(row, 'delivery_fee_piasters'),
    minimumOrderPiasters: rowInt(row, 'minimum_order_piasters'),
    estimatedMinutes:
        '${rowInt(row, 'estimated_min_minutes', 30)}-${rowInt(row, 'estimated_max_minutes', 45)} دقيقة',
    isOpen: rowBool(row, 'is_open') && rowBool(row, 'accepts_orders', true),
    walletProvider: walletProviderFromDatabase(
      paymentMethod == null
          ? null
          : rowNullableString(paymentMethod, 'provider'),
    ),
    walletNumber: paymentMethod == null
        ? rowString(row, 'phone')
        : rowString(paymentMethod, 'wallet_number'),
    walletAccountName: paymentMethod == null
        ? rowString(row, 'name')
        : rowString(paymentMethod, 'account_name'),
    phone: rowString(row, 'phone'),
    status: rowString(row, 'status', 'approved'),
    commissionRateBps: rowInt(row, 'commission_rate_bps', 500),
    offerLabel: offerLabel,
    openingLabel: opening == null || closing == null
        ? null
        : '${opening.substring(0, 5)} - ${closing.substring(0, 5)}',
    imageUrl: imagePath == null
        ? null
        : client.storage.from('restaurant-images').getPublicUrl(imagePath),
  );
}

MenuItem menuItemFromRow(
  SupabaseClient client,
  SupabaseRow row, {
  required String categoryName,
}) {
  final imagePath = rowNullableString(row, 'image_path');
  final salePrice = row['sale_price_piasters'] == null
      ? null
      : rowInt(row, 'sale_price_piasters');
  final startsAt = DateTime.tryParse(rowString(row, 'sale_starts_at'));
  final endsAt = DateTime.tryParse(rowString(row, 'sale_ends_at'));
  final now = DateTime.now().toUtc();
  final saleIsActive =
      rowBool(row, 'is_discount_approved') &&
      salePrice != null &&
      (startsAt == null || !startsAt.toUtc().isAfter(now)) &&
      (endsAt == null || endsAt.toUtc().isAfter(now));

  return MenuItem(
    id: rowString(row, 'id'),
    restaurantId: rowString(row, 'restaurant_id'),
    category: categoryName,
    name: rowString(row, 'name'),
    description: rowString(row, 'description'),
    pricePiasters: rowInt(row, 'price_piasters'),
    discountPricePiasters: saleIsActive ? salePrice : null,
    isAvailable: rowBool(row, 'is_available', true),
    imageUrl: imagePath == null
        ? null
        : client.storage.from('restaurant-images').getPublicUrl(imagePath),
  );
}
