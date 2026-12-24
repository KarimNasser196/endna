import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../error/failure.dart';

typedef SupabaseRow = Map<String, dynamic>;

int rowInt(SupabaseRow row, String key, [int fallback = 0]) {
  final value = row[key];
  return switch (value) {
    int() => value,
    num() => value.toInt(),
    String() => int.tryParse(value) ?? fallback,
    _ => fallback,
  };
}

double rowDouble(SupabaseRow row, String key, [double fallback = 0]) {
  final value = row[key];
  return switch (value) {
    num() => value.toDouble(),
    String() => double.tryParse(value) ?? fallback,
    _ => fallback,
  };
}

double? rowNullableDouble(SupabaseRow row, String key) {
  final value = row[key];
  return switch (value) {
    num() => value.toDouble(),
    String() => double.tryParse(value),
    _ => null,
  };
}

String rowString(SupabaseRow row, String key, [String fallback = '']) {
  final value = row[key];
  return value == null ? fallback : value.toString();
}

String? rowNullableString(SupabaseRow row, String key) {
  final value = row[key]?.toString().trim();
  return value == null || value.isEmpty ? null : value;
}

bool rowBool(SupabaseRow row, String key, [bool fallback = false]) {
  final value = row[key];
  return value is bool ? value : fallback;
}

DateTime rowDateTime(SupabaseRow row, String key) {
  return DateTime.tryParse(rowString(row, key))?.toLocal() ?? DateTime.now();
}

List<SupabaseRow> rowList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

Failure mapSupabaseFailure(Object error) {
  if (error is Failure) return error;
  if (error is SocketException) return const NetworkFailure();

  if (error is AuthException) {
    final message = error.message.toLowerCase();
    if (message.contains('invalid login credentials')) {
      return const AuthFailure(
        message: 'الإيميل أو كلمة المرور غلط.',
        code: 'invalid_credentials',
      );
    }
    if (message.contains('email not confirmed')) {
      return const AuthFailure(
        message: 'أكد إيميلك من الرسالة اللي وصلتك وبعدين سجل دخول.',
        code: 'email_not_confirmed',
      );
    }
    if (message.contains('user already registered')) {
      return const AuthFailure(
        message: 'الإيميل ده مسجل قبل كده. سجل دخول.',
        code: 'already_registered',
      );
    }
    if (message.contains('password')) {
      return const ValidationFailure(
        'كلمة المرور ضعيفة. اختار كلمة مرور أقوى.',
        code: 'weak_password',
      );
    }
    return AuthFailure(message: error.message, code: error.code);
  }

  if (error is PostgrestException) {
    final code = error.message.trim();
    return switch (code) {
      'AUTH_REQUIRED' || 'PROFILE_INACTIVE_OR_MISSING' => const AuthFailure(),
      'FORBIDDEN_ROLE' => const PermissionFailure(),
      'RESTAURANT_NOT_ACCEPTING_ORDERS' => const ValidationFailure(
        'المطعم مش بيستقبل طلبات دلوقتي.',
        code: 'restaurant_closed',
      ),
      'MINIMUM_ORDER_NOT_MET' => const ValidationFailure(
        'لسه ما وصلتش للحد الأدنى للطلب.',
        code: 'minimum_order_not_met',
      ),
      'ITEM_UNAVAILABLE_OR_INVALID' => const ValidationFailure(
        'في صنف في السلة بقى غير متاح. راجع السلة وحاول تاني.',
        code: 'item_unavailable',
      ),
      'RESTAURANT_COMMISSION_BALANCE_LOW' ||
      'INSUFFICIENT_COMMISSION_BALANCE' => const ValidationFailure(
        'المطعم مش قادر يستقبل الطلب دلوقتي. جرّب مطعم تاني أو بعد شوية.',
        code: 'commission_balance_low',
      ),
      'RESTAURANT_WALLET_NOT_CONFIGURED' => const ValidationFailure(
        'المطعم لسه ما فعّلش الدفع بالمحفظة. اختار كاش.',
        code: 'wallet_not_configured',
      ),
      'PAYMENT_DEADLINE_EXPIRED' => const ValidationFailure(
        'مهلة الدفع خلصت. اعمل طلب جديد.',
        code: 'payment_deadline_expired',
      ),
      'INVALID_PHONE' || 'INVALID_SENDER_WALLET' => const ValidationFailure(
        'اكتب رقم موبايل مصري صحيح من 11 رقم.',
        code: 'invalid_phone',
      ),
      'ORDER_NOT_FOUND' || 'RESTAURANT_NOT_FOUND' => const ValidationFailure(
        'مش لاقيين البيانات دي.',
        code: 'not_found',
      ),
      _ when error.code == '23505' => const ValidationFailure(
        'العملية دي مسجلة قبل كده. راجع مرجع التحويل.',
        code: 'duplicate_reference',
      ),
      _ when error.code == '42501' => const PermissionFailure(),
      _ => ServerFailure(code: error.code),
    };
  }

  return const UnknownFailure();
}
