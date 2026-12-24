import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/supabase_helpers.dart';
import '../../../../core/error/failure.dart';
import '../../../cart/domain/entities/cart.dart';
import '../../../catalog/data/models/catalog_mapper.dart';
import '../../../catalog/domain/entities/catalog_entities.dart';
import '../../domain/entities/order_entities.dart';
import 'order_datasource.dart';

class SupabaseOrderDataSource implements OrderDataSource {
  const SupabaseOrderDataSource(this._client);

  final SupabaseClient _client;

  static const _orderSelect = '*, order_items(*), payments(*), restaurants(*)';

  @override
  Future<List<EndnaOrder>> fetchOrders() async {
    if (_client.auth.currentUser == null) return const [];
    final rows = await _client
        .from('orders')
        .select(_orderSelect)
        .order('created_at', ascending: false)
        .limit(200);
    return [for (final row in rowList(rows)) _orderFromRow(row)];
  }

  @override
  Future<EndnaOrder> createOrder(CreateOrderParams params) async {
    final restaurant = params.cart.restaurant;
    if (restaurant == null || params.cart.isEmpty) {
      throw const ValidationFailure('السلة فاضية.', code: 'empty_cart');
    }

    final result = await _client.rpc(
      'create_order',
      params: {
        'p_restaurant_id': restaurant.id,
        'p_items': [
          for (final item in params.cart.items)
            {
              'menu_item_id': item.item.id,
              'quantity': item.quantity,
              'note': item.notes,
            },
        ],
        'p_customer_name': params.customerName,
        'p_customer_phone': params.customerPhone,
        'p_delivery_address': params.address,
        'p_landmark': params.landmark,
        'p_customer_note': null,
        'p_payment_method': params.paymentMethod == PaymentMethod.wallet
            ? 'wallet'
            : 'cash',
        'p_idempotency_key': params.idempotencyKey,
        'p_delivery_area': params.deliveryArea,
        'p_delivery_latitude': params.deliveryLatitude,
        'p_delivery_longitude': params.deliveryLongitude,
      },
    );
    return _fetchOrder(_rpcOrderId(result));
  }

  @override
  Future<EndnaOrder> submitWalletPayment({
    required String orderId,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
    String? receiptSha256,
  }) async {
    await _client.rpc(
      'submit_wallet_payment',
      params: {
        'p_order_id': orderId,
        'p_sender_wallet_number': senderWalletNumber,
        'p_transaction_reference': transactionReference,
        'p_receipt_path': receiptPath,
        'p_receipt_sha256': receiptSha256,
      },
    );
    return _fetchOrder(orderId);
  }

  @override
  Future<EndnaOrder> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    PaymentStatus? paymentStatus,
    String? reason,
  }) async {
    if (status == OrderStatus.accepted && paymentStatus == PaymentStatus.paid) {
      await _client.rpc(
        'restaurant_review_wallet_payment',
        params: {
          'p_order_id': orderId,
          'p_decision': 'confirm_and_accept',
          'p_reason': reason,
        },
      );
    } else if (status == OrderStatus.pending &&
        paymentStatus == PaymentStatus.paymentRejected) {
      await _client.rpc(
        'restaurant_review_wallet_payment',
        params: {
          'p_order_id': orderId,
          'p_decision': 'not_received',
          'p_reason': reason ?? 'لم يصل التحويل',
        },
      );
    } else if (status == OrderStatus.rejected &&
        paymentStatus == PaymentStatus.refundPending) {
      await _client.rpc(
        'restaurant_review_wallet_payment',
        params: {
          'p_order_id': orderId,
          'p_decision': 'received_but_reject',
          'p_reason': reason ?? 'المطعم رفض الطلب بعد استلام الدفع',
        },
      );
    } else if (status == OrderStatus.accepted) {
      await _client.rpc(
        'restaurant_accept_order',
        params: {'p_order_id': orderId},
      );
    } else if (status == OrderStatus.rejected) {
      await _client.rpc(
        'restaurant_reject_order',
        params: {
          'p_order_id': orderId,
          'p_reason': reason ?? 'المطعم رفض الطلب',
        },
      );
    } else if (status == OrderStatus.cancelled) {
      await _client.rpc(
        'customer_cancel_order',
        params: {'p_order_id': orderId, 'p_reason': reason},
      );
    } else {
      await _client.rpc(
        'restaurant_update_order_status',
        params: {
          'p_order_id': orderId,
          'p_new_status': _orderStatusToDatabase(status),
          'p_reason': reason,
          'p_failed_delivery_fault': status == OrderStatus.failedDelivery
              ? 'unknown'
              : null,
        },
      );
    }
    return _fetchOrder(orderId);
  }

  @override
  Future<void> confirmRefund({
    required String orderId,
    required bool received,
  }) async {
    final refund = await _client
        .from('refunds')
        .select('id')
        .eq('order_id', orderId)
        .order('created_at', ascending: false)
        .limit(1)
        .single();
    await _client.rpc(
      'customer_confirm_refund',
      params: {'p_refund_id': refund['id'], 'p_received': received},
    );
  }

  @override
  Future<void> markRefundSent({
    required String orderId,
    required String refundReference,
  }) async {
    final refund = await _client
        .from('refunds')
        .select('id')
        .eq('order_id', orderId)
        .order('created_at', ascending: false)
        .limit(1)
        .single();
    await _client.rpc(
      'restaurant_mark_refund_sent',
      params: {
        'p_refund_id': refund['id'],
        'p_refund_reference': refundReference,
      },
    );
  }

  @override
  Future<void> createReview({
    required String orderId,
    required int rating,
    required String comment,
  }) async {
    await _client.rpc(
      'create_review',
      params: {'p_order_id': orderId, 'p_rating': rating, 'p_comment': comment},
    );
  }

  @override
  Future<void> createComplaint({
    required String? orderId,
    required String? restaurantId,
    required String subject,
    required String details,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('AUTH_REQUIRED');
    await _client.from('complaints').insert({
      'customer_id': user.id,
      'order_id': orderId,
      'restaurant_id': restaurantId,
      'subject': subject,
      'details': details,
      'status': 'open',
    });
  }

  Future<EndnaOrder> _fetchOrder(String orderId) async {
    final row = await _client
        .from('orders')
        .select(_orderSelect)
        .eq('id', orderId)
        .single();
    return _orderFromRow(row);
  }

  String _rpcOrderId(Object? result) {
    if (result is Map) {
      return rowString(Map<String, dynamic>.from(result), 'id');
    }
    if (result is List && result.isNotEmpty && result.first is Map) {
      return rowString(Map<String, dynamic>.from(result.first as Map), 'id');
    }
    throw const ServerFailure(code: 'invalid_rpc_response');
  }

  EndnaOrder _orderFromRow(SupabaseRow row) {
    final restaurantRow = row['restaurants'] is Map
        ? Map<String, dynamic>.from(row['restaurants'] as Map)
        : <String, dynamic>{
            'id': rowString(row, 'restaurant_id'),
            'name': rowString(row, 'restaurant_name_snapshot'),
            'phone': '',
            'status': 'approved',
          };
    final payments = rowList(row['payments']);
    final payment = payments.isEmpty ? null : payments.first;
    final paymentMethod = payment == null
        ? null
        : <String, dynamic>{
            'provider': payment['provider'],
            'wallet_number': payment['destination_wallet_number'],
            'account_name': payment['destination_account_name'],
          };

    final items = [
      for (final item in rowList(row['order_items']))
        CartItem(
          item: MenuItem(
            id:
                rowNullableString(item, 'menu_item_id') ??
                rowString(item, 'id'),
            restaurantId: rowString(row, 'restaurant_id'),
            category: 'الطلب',
            name: rowString(item, 'item_name_snapshot'),
            description: '',
            pricePiasters: rowInt(item, 'unit_price_piasters'),
          ),
          quantity: rowInt(item, 'quantity', 1),
          notes: rowNullableString(item, 'note'),
        ),
    ];

    return EndnaOrder(
      id: rowString(row, 'id'),
      orderNumber: rowInt(row, 'order_number').toString(),
      restaurant: restaurantFromRow(
        _client,
        restaurantRow,
        paymentMethod: paymentMethod,
      ),
      items: items,
      customerName: rowString(row, 'customer_name'),
      customerPhone: rowString(row, 'customer_phone'),
      address: rowString(row, 'delivery_address'),
      landmark: rowNullableString(row, 'landmark'),
      deliveryArea: rowNullableString(row, 'delivery_area'),
      deliveryLatitude: rowNullableDouble(row, 'delivery_latitude'),
      deliveryLongitude: rowNullableDouble(row, 'delivery_longitude'),
      status: _orderStatusFromDatabase(rowNullableString(row, 'status')),
      paymentMethod: rowString(row, 'payment_method') == 'wallet'
          ? PaymentMethod.wallet
          : PaymentMethod.cash,
      paymentStatus: _paymentStatusFromDatabase(
        rowNullableString(row, 'payment_status'),
      ),
      subtotalPiasters: rowInt(row, 'subtotal_piasters'),
      deliveryFeePiasters: rowInt(row, 'delivery_fee_piasters'),
      totalPiasters: rowInt(row, 'total_piasters'),
      commissionPiasters: rowInt(row, 'commission_piasters'),
      createdAt: rowDateTime(row, 'created_at'),
      senderWalletNumber: payment == null
          ? null
          : rowNullableString(payment, 'sender_wallet_number'),
      transactionReference: payment == null
          ? null
          : rowNullableString(payment, 'transaction_reference'),
      rejectReason:
          rowNullableString(row, 'reject_reason') ??
          rowNullableString(row, 'cancellation_reason') ??
          rowNullableString(row, 'failed_delivery_reason'),
    );
  }

  OrderStatus _orderStatusFromDatabase(String? value) => switch (value) {
    'accepted' => OrderStatus.accepted,
    'preparing' => OrderStatus.preparing,
    'out_for_delivery' => OrderStatus.outForDelivery,
    'delivered' => OrderStatus.delivered,
    'rejected' => OrderStatus.rejected,
    'cancelled' => OrderStatus.cancelled,
    'expired' => OrderStatus.expired,
    'failed_delivery' => OrderStatus.failedDelivery,
    _ => OrderStatus.pending,
  };

  String _orderStatusToDatabase(OrderStatus status) => switch (status) {
    OrderStatus.pending => 'pending',
    OrderStatus.accepted => 'accepted',
    OrderStatus.preparing => 'preparing',
    OrderStatus.outForDelivery => 'out_for_delivery',
    OrderStatus.delivered => 'delivered',
    OrderStatus.rejected => 'rejected',
    OrderStatus.cancelled => 'cancelled',
    OrderStatus.expired => 'expired',
    OrderStatus.failedDelivery => 'failed_delivery',
  };

  PaymentStatus _paymentStatusFromDatabase(String? value) => switch (value) {
    'awaiting_payment' => PaymentStatus.awaitingPayment,
    'payment_submitted' => PaymentStatus.paymentSubmitted,
    'paid' => PaymentStatus.paid,
    'payment_rejected' => PaymentStatus.paymentRejected,
    'payment_verification_required' =>
      PaymentStatus.paymentVerificationRequired,
    'refund_pending' || 'refund_disputed' => PaymentStatus.refundPending,
    'refunded' => PaymentStatus.refunded,
    'collected' => PaymentStatus.collected,
    'not_collected' => PaymentStatus.notCollected,
    _ => PaymentStatus.cashOnDelivery,
  };

  @override
  Future<void> resolveUnverifiedPayment({
    required String orderId,
    required bool received,
  }) async {
    await _client.rpc(
      'resolve_unverified_wallet_payment',
      params: {
        'p_order_id': orderId,
        'p_received': received,
        'p_reason': received
            ? 'المطعم أكد وصول التحويل بعد انتهاء الطلب'
            : 'المطعم أكد أن التحويل لم يصل',
      },
    );
  }
}
