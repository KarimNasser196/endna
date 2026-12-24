import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/supabase_helpers.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/app_user.dart';

abstract interface class AuthDataSource {
  Future<AppUser?> fetchCurrentUser();
  Future<AppUser> signIn({required String email, required String password});
  Future<AppUser> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
  });
  Future<void> signOut();
  Future<void> resetPassword(String email);
  Future<void> updatePassword(String password);
  Future<void> signInWithGoogle();
  Future<AppUser> updateProfile({
    required String fullName,
    required String phone,
  });
  Future<void> requestAccountDeletion(String? reason);
}

class SupabaseAuthDataSource implements AuthDataSource {
  const SupabaseAuthDataSource(this._client);

  final SupabaseClient _client;

  @override
  Future<AppUser?> fetchCurrentUser() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return _fetchProfile(user);
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = response.user;
    if (user == null) throw const AuthFailure();
    return _fetchProfile(user);
  }

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
  }) async {
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim(), 'phone': phone.trim()},
    );
    final user = response.user;
    if (user == null || response.session == null) {
      throw const AuthFailure(
        message: 'بعتنا رسالة تأكيد للإيميل. أكد حسابك وبعدين سجل دخول.',
        code: 'email_confirmation_required',
      );
    }
    return _fetchProfile(user);
  }

  @override
  Future<void> signOut() async {
    final user = _client.auth.currentUser;
    if (user != null) {
      await _client
          .from('user_devices')
          .update({'is_active': false})
          .eq('user_id', user.id);
    }
    await _client.auth.signOut();
  }

  @override
  Future<void> resetPassword(String email) {
    return _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: kIsWeb ? Uri.base.origin : 'com.endna.app://login-callback',
    );
  }

  @override
  Future<void> updatePassword(String password) async {
    if (_client.auth.currentSession == null) {
      final code = Uri.base.queryParameters['code'];
      if (code == null || code.isEmpty) {
        throw const AuthFailure(
          message: 'رابط استعادة كلمة المرور غير صالح أو انتهت صلاحيته.',
          code: 'recovery_link_invalid',
        );
      }
      await _client.auth.exchangeCodeForSession(code);
    }
    await _client.auth.updateUser(UserAttributes(password: password));
  }

  @override
  Future<void> signInWithGoogle() async {
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? Uri.base.origin : 'com.endna.app://login-callback',
    );
  }

  @override
  Future<AppUser> updateProfile({
    required String fullName,
    required String phone,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthFailure();
    await _client
        .from('profiles')
        .update({'full_name': fullName.trim(), 'phone': phone.trim()})
        .eq('id', user.id);
    return _fetchProfile(user);
  }

  @override
  Future<void> requestAccountDeletion(String? reason) async {
    await _client.rpc('request_account_deletion', params: {'p_reason': reason});
  }

  Future<AppUser> _fetchProfile(User user) async {
    SupabaseRow? profile;
    for (var attempt = 0; attempt < 4 && profile == null; attempt++) {
      profile = await _client
          .from('profiles')
          .select('id, role, full_name, phone, is_active')
          .eq('id', user.id)
          .maybeSingle();
      if (profile == null) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }

    if (profile == null) {
      throw const AuthFailure(
        message: 'الحساب اتعمل لكن بياناته لسه بتتجهز. جرّب تسجل دخول تاني.',
        code: 'profile_missing',
      );
    }

    final role = UserRole.fromDatabase(rowNullableString(profile, 'role'));
    String? restaurantId;
    if (role == UserRole.restaurantOwner) {
      final restaurant = await _client
          .from('restaurants')
          .select('id')
          .eq('owner_id', user.id)
          .order('created_at')
          .limit(1)
          .maybeSingle();
      restaurantId = restaurant == null
          ? null
          : rowNullableString(restaurant, 'id');
    }

    return AppUser(
      id: user.id,
      email: user.email ?? '',
      fullName: rowString(profile, 'full_name'),
      phone: rowNullableString(profile, 'phone'),
      role: role,
      restaurantId: restaurantId,
      isActive: rowBool(profile, 'is_active', true),
    );
  }
}
