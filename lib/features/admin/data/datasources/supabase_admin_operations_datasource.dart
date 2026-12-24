import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/supabase_helpers.dart';
import '../../domain/entities/admin_operations.dart';
import 'admin_operations_datasource.dart';

class SupabaseAdminOperationsDataSource implements AdminOperationsDataSource {
  const SupabaseAdminOperationsDataSource(this._client);
  final SupabaseClient _client;

  @override
  Future<AdminOperations> fetchOperations() async {
    final results = await Future.wait([
      _client
          .from('topup_requests')
          .select('*, restaurants(name)')
          .order('created_at', ascending: false)
          .limit(100),
      _client
          .from('offers')
          .select('*, restaurants(name)')
          .order('created_at', ascending: false)
          .limit(100),
      _client
          .from('complaints')
          .select()
          .order('created_at', ascending: false)
          .limit(100),
      _client
          .from('reviews')
          .select()
          .order('created_at', ascending: false)
          .limit(100),
      _client
          .from('account_deletion_requests')
          .select()
          .order('created_at', ascending: false)
          .limit(100),
    ]);
    return AdminOperations(
      topups: results[0].map((row) {
        final restaurant = row['restaurants'];
        return AdminTopup(
          id: rowString(row, 'id'),
          restaurantId: rowString(row, 'restaurant_id'),
          restaurantName: restaurant is Map
              ? restaurant['name']?.toString() ?? 'مطعم'
              : 'مطعم',
          amountPiasters: rowInt(row, 'amount_piasters'),
          status: rowString(row, 'status'),
          senderWalletNumber: rowNullableString(row, 'sender_wallet_number'),
          transactionReference: rowNullableString(row, 'transaction_reference'),
          receiptPath: rowNullableString(row, 'receipt_path'),
          createdAt: rowDateTime(row, 'created_at'),
        );
      }).toList(),
      offers: results[1].map((row) {
        final restaurant = row['restaurants'];
        return AdminOffer(
          id: rowString(row, 'id'),
          restaurantName: restaurant is Map
              ? restaurant['name']?.toString() ?? 'مطعم'
              : 'مطعم',
          title: rowString(row, 'title'),
          description: rowString(row, 'description'),
          status: rowString(row, 'status'),
        );
      }).toList(),
      complaints: results[2]
          .map(
            (row) => AdminComplaint(
              id: rowString(row, 'id'),
              subject: rowString(row, 'subject'),
              details: rowString(row, 'details'),
              status: rowString(row, 'status'),
              orderId: rowNullableString(row, 'order_id'),
            ),
          )
          .toList(),
      reviews: results[3]
          .map(
            (row) => AdminReview(
              id: rowString(row, 'id'),
              rating: rowInt(row, 'rating'),
              comment: rowString(row, 'comment'),
              isHidden: rowBool(row, 'is_hidden'),
            ),
          )
          .toList(),
      deletionRequests: results[4]
          .map(
            (row) => AdminDeletionRequest(
              id: rowString(row, 'id'),
              userId: rowString(row, 'user_id'),
              status: rowString(row, 'status'),
              reason: rowNullableString(row, 'reason'),
            ),
          )
          .toList(),
    );
  }

  @override
  Future<void> reviewTopup({
    required String id,
    required bool approve,
    String? rejectionReason,
  }) async {
    await _client.rpc(
      'admin_review_topup',
      params: {
        'p_topup_id': id,
        'p_approve': approve,
        'p_rejection_reason': rejectionReason,
      },
    );
  }

  @override
  Future<void> adjustBalance({
    required String restaurantId,
    required int amountDeltaPiasters,
    required String reason,
  }) async {
    await _client.rpc(
      'admin_adjust_commission_balance',
      params: {
        'p_restaurant_id': restaurantId,
        'p_amount_delta_piasters': amountDeltaPiasters,
        'p_reason': reason,
      },
    );
  }

  @override
  Future<void> setRestaurantStatus({
    required String restaurantId,
    required String status,
    required int commissionRateBps,
  }) async {
    await _client.rpc(
      'admin_set_restaurant_controls',
      params: {
        'p_restaurant_id': restaurantId,
        'p_status': status,
        'p_commission_rate_bps': commissionRateBps,
        'p_credit_limit_piasters': 5000,
        'p_low_balance_threshold_piasters': 5000,
      },
    );
  }

  @override
  Future<void> reviewOffer({required String id, required bool approve}) async {
    await _client.rpc(
      'admin_review_offer',
      params: {'p_offer_id': id, 'p_approve': approve},
    );
  }

  @override
  Future<void> resolveFailedDelivery({
    required String orderId,
    required bool captureCommission,
    required bool refundCustomer,
    required String reason,
  }) async {
    await _client.rpc(
      'admin_resolve_failed_delivery',
      params: {
        'p_order_id': orderId,
        'p_capture_commission': captureCommission,
        'p_refund_customer': refundCustomer,
        'p_reason': reason,
      },
    );
  }

  @override
  Future<void> updateComplaint({
    required String id,
    required String status,
  }) async {
    await _client.from('complaints').update({'status': status}).eq('id', id);
  }

  @override
  Future<void> setReviewHidden({
    required String id,
    required bool hidden,
  }) async {
    await _client.rpc(
      'admin_set_review_hidden',
      params: {'p_review_id': id, 'p_hidden': hidden},
    );
  }
}
