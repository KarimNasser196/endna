import 'package:equatable/equatable.dart';

import '../../../cart/domain/entities/cart.dart';
import '../../../catalog/domain/entities/catalog_entities.dart';

enum OrderStatus {
  pending('بانتظار المطعم'),
  accepted('المطعم قبل الطلب'),
  preparing('بيجهز طلبك'),
  outForDelivery('خرج للتوصيل'),
  delivered('اتسلم'),
  rejected('المطعم رفض الطلب'),
  cancelled('اتلغى'),
  expired('انتهت مهلة الدفع'),
  failedDelivery('فشل التوصيل');

  const OrderStatus(this.label);
  final String label;
}

enum PaymentMethod {
  cash('كاش عند الاستلام'),
  wallet('محفظة إلكترونية');

  const PaymentMethod(this.label);
  final String label;
}

enum PaymentStatus {
  cashOnDelivery('الدفع عند الاستلام'),
  awaitingPayment('بانتظار التحويل'),
  paymentSubmitted('بانتظار مراجعة المطعم'),
  paid('مدفوع'),
  paymentRejected('المطعم لم يؤكد التحويل'),
  paymentVerificationRequired('محتاج تحقق من التحويل'),
  refundPending('الاسترداد معلق'),
  refunded('تم الاسترداد'),
  collected('تم تحصيل الكاش'),
  notCollected('لم يتم تحصيل الكاش');

  const PaymentStatus(this.label);
  final String label;
}

class EndnaOrder extends Equatable {
  const EndnaOrder({
    required this.id,
    required this.orderNumber,
    required this.restaurant,
    required this.items,
    required this.customerName,
    required this.customerPhone,
    required this.address,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.subtotalPiasters,
    required this.deliveryFeePiasters,
    required this.totalPiasters,
    required this.commissionPiasters,
    required this.createdAt,
    this.landmark,
    this.deliveryArea,
    this.deliveryLatitude,
    this.deliveryLongitude,
    this.senderWalletNumber,
    this.transactionReference,
    this.rejectReason,
  });

  final String id;
  final String orderNumber;
  final Restaurant restaurant;
  final List<CartItem> items;
  final String customerName;
  final String customerPhone;
  final String address;
  final String? landmark;
  final String? deliveryArea;
  final double? deliveryLatitude;
  final double? deliveryLongitude;
  final OrderStatus status;
  final PaymentMethod paymentMethod;
  final PaymentStatus paymentStatus;
  final int subtotalPiasters;
  final int deliveryFeePiasters;
  final int totalPiasters;
  final int commissionPiasters;
  final DateTime createdAt;
  final String? senderWalletNumber;
  final String? transactionReference;
  final String? rejectReason;

  EndnaOrder copyWith({
    OrderStatus? status,
    PaymentStatus? paymentStatus,
    String? senderWalletNumber,
    String? transactionReference,
    String? rejectReason,
  }) {
    return EndnaOrder(
      id: id,
      orderNumber: orderNumber,
      restaurant: restaurant,
      items: items,
      customerName: customerName,
      customerPhone: customerPhone,
      address: address,
      landmark: landmark,
      deliveryArea: deliveryArea,
      deliveryLatitude: deliveryLatitude,
      deliveryLongitude: deliveryLongitude,
      status: status ?? this.status,
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      subtotalPiasters: subtotalPiasters,
      deliveryFeePiasters: deliveryFeePiasters,
      totalPiasters: totalPiasters,
      commissionPiasters: commissionPiasters,
      createdAt: createdAt,
      senderWalletNumber: senderWalletNumber ?? this.senderWalletNumber,
      transactionReference: transactionReference ?? this.transactionReference,
      rejectReason: rejectReason ?? this.rejectReason,
    );
  }

  @override
  List<Object?> get props => [id, status, paymentStatus, totalPiasters];
}

class CreateOrderParams extends Equatable {
  const CreateOrderParams({
    required this.cart,
    required this.customerName,
    required this.customerPhone,
    required this.address,
    required this.paymentMethod,
    required this.idempotencyKey,
    this.landmark,
    this.deliveryArea = 'إنشاص الرمل',
    this.deliveryLatitude,
    this.deliveryLongitude,
  });

  final Cart cart;
  final String customerName;
  final String customerPhone;
  final String address;
  final String? landmark;
  final String deliveryArea;
  final double? deliveryLatitude;
  final double? deliveryLongitude;
  final PaymentMethod paymentMethod;
  final String idempotencyKey;

  @override
  List<Object?> get props => [
    cart,
    customerPhone,
    paymentMethod,
    idempotencyKey,
  ];
}
