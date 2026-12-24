import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/device_registration.dart';

abstract interface class NotificationDataSource {
  Future<void> registerDevice(DeviceRegistration registration);
  Future<void> deactivateDevice(String fcmToken);
}

class SupabaseNotificationDataSource implements NotificationDataSource {
  const SupabaseNotificationDataSource(this._client);

  final SupabaseClient _client;

  @override
  Future<void> registerDevice(DeviceRegistration registration) async {
    await _client.from('user_devices').upsert({
      'user_id': registration.userId,
      'fcm_token': registration.fcmToken,
      'platform': registration.platform,
      'app_role': registration.appRole,
      'is_active': true,
      'last_seen_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'fcm_token');
  }

  @override
  Future<void> deactivateDevice(String fcmToken) async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    await _client
        .from('user_devices')
        .update({'is_active': false})
        .eq('user_id', user.id)
        .eq('fcm_token', fcmToken);
  }
}
