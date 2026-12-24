import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/supabase_helpers.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/commission_wallet.dart';
import 'commission_wallet_datasource.dart';

class SupabaseCommissionWalletDataSource implements CommissionWalletDataSource {
  const SupabaseCommissionWalletDataSource(this._client);

  final SupabaseClient _client;

  @override
  Future<CommissionWallet> fetchWallet(String restaurantId) async {
    final resolvedRestaurantId = await _resolveRestaurantId(restaurantId);

    if (resolvedRestaurantId == null) {
      return _fetchAdminAggregate();
    }

    final results = await Future.wait<dynamic>([
      _client
          .from('restaurant_commission_wallets')
          .select()
          .eq('restaurant_id', resolvedRestaurantId)
          .maybeSingle(),
      _client
          .from('restaurants')
          .select('commission_rate_bps')
          .eq('id', resolvedRestaurantId)
          .maybeSingle(),
      _client
          .from('commission_ledger')
          .select('*, orders(order_number)')
          .eq('restaurant_id', resolvedRestaurantId)
          .order('created_at', ascending: false)
          .limit(100),
    ]);

    final wallet = results[0] as SupabaseRow?;
    if (wallet == null) {
      throw const ValidationFailure(
        'لسه مفيش مطعم مربوط بحسابك.',
        code: 'restaurant_missing',
      );
    }
    final restaurant = results[1] as SupabaseRow?;

    return CommissionWallet(
      availablePiasters: rowInt(wallet, 'available_balance_piasters'),
      heldPiasters: rowInt(wallet, 'held_balance_piasters'),
      commissionRateBps: restaurant == null
          ? 500
          : rowInt(restaurant, 'commission_rate_bps', 500),
      creditLimitPiasters: rowInt(wallet, 'credit_limit_piasters'),
      entries: [
        for (final row in rowList(results[2])) _ledgerEntryFromRow(row),
      ],
    );
  }

  @override
  Future<CommissionWallet> requestTopup({
    required String restaurantId,
    required int amountPiasters,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
  }) async {
    final resolvedRestaurantId = await _resolveRestaurantId(restaurantId);
    if (resolvedRestaurantId == null) {
      throw const ValidationFailure(
        'لسه مفيش مطعم مربوط بحسابك.',
        code: 'restaurant_missing',
      );
    }

    await _client.rpc(
      'request_commission_topup',
      params: {
        'p_restaurant_id': resolvedRestaurantId,
        'p_amount_piasters': amountPiasters,
        'p_method': 'wallet',
        'p_provider': _providerForPhone(senderWalletNumber),
        'p_sender_wallet_number': senderWalletNumber,
        'p_transaction_reference': transactionReference,
        'p_receipt_path': receiptPath,
      },
    );
    return fetchWallet(resolvedRestaurantId);
  }

  Future<String?> _resolveRestaurantId(String restaurantId) async {
    if (restaurantId.trim().isNotEmpty) return restaurantId;
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthFailure();

    final profile = await _client
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();
    if (profile != null && rowString(profile, 'role') == 'admin') {
      return null;
    }

    final restaurant = await _client
        .from('restaurants')
        .select('id')
        .eq('owner_id', user.id)
        .order('created_at')
        .limit(1)
        .maybeSingle();
    return restaurant == null ? null : rowNullableString(restaurant, 'id');
  }

  Future<CommissionWallet> _fetchAdminAggregate() async {
    final results = await Future.wait<dynamic>([
      _client.from('restaurant_commission_wallets').select(),
      _client.from('restaurants').select('commission_rate_bps').limit(1),
      _client
          .from('commission_ledger')
          .select('*, orders(order_number)')
          .order('created_at', ascending: false)
          .limit(100),
    ]);
    final wallets = rowList(results[0]);
    final restaurants = rowList(results[1]);

    return CommissionWallet(
      availablePiasters: wallets.fold(
        0,
        (sum, row) => sum + rowInt(row, 'available_balance_piasters'),
      ),
      heldPiasters: wallets.fold(
        0,
        (sum, row) => sum + rowInt(row, 'held_balance_piasters'),
      ),
      commissionRateBps: restaurants.isEmpty
          ? 500
          : rowInt(restaurants.first, 'commission_rate_bps', 500),
      creditLimitPiasters: wallets.fold(
        0,
        (sum, row) => sum + rowInt(row, 'credit_limit_piasters'),
      ),
      entries: [
        for (final row in rowList(results[2])) _ledgerEntryFromRow(row),
      ],
    );
  }

  LedgerEntry _ledgerEntryFromRow(SupabaseRow row) {
    final type = switch (rowString(row, 'entry_type')) {
      'topup' => LedgerEntryType.topup,
      'commission_hold' => LedgerEntryType.commissionHold,
      'commission_capture' => LedgerEntryType.commissionCapture,
      'commission_release' => LedgerEntryType.commissionRelease,
      _ => LedgerEntryType.manualAdjustment,
    };
    final availableDelta = rowInt(row, 'available_delta_piasters');
    final heldDelta = rowInt(row, 'held_delta_piasters');
    final amount = switch (type) {
      LedgerEntryType.commissionHold => -heldDelta,
      LedgerEntryType.commissionCapture => heldDelta,
      _ => availableDelta,
    };
    final order = row['orders'] is Map
        ? Map<String, dynamic>.from(row['orders'] as Map)
        : null;

    return LedgerEntry(
      id: rowString(row, 'id'),
      type: type,
      amountPiasters: amount,
      createdAt: rowDateTime(row, 'created_at'),
      orderNumber: order == null
          ? null
          : rowInt(order, 'order_number').toString(),
      reason: rowNullableString(row, 'reason'),
    );
  }

  String _providerForPhone(String phone) {
    if (phone.startsWith('011')) return 'e_and_money';
    if (phone.startsWith('012')) return 'orange_cash';
    if (phone.startsWith('015')) return 'we_pay';
    return 'vodafone_cash';
  }
}
