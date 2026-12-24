import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/app_role.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/services/notification_service.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../domain/entities/device_registration.dart';
import '../../domain/usecases/notification_usecases.dart';

sealed class NotificationState {
  const NotificationState();
}

final class NotificationInitial extends NotificationState {
  const NotificationInitial();
}

final class NotificationRegistered extends NotificationState {
  const NotificationRegistered();
}

final class NotificationPermissionDenied extends NotificationState {
  const NotificationPermissionDenied();
}

final class NotificationError extends NotificationState {
  const NotificationError(this.failure);
  final Failure failure;
}

class NotificationCubit extends Cubit<NotificationState> {
  NotificationCubit({
    required this._registerDevice,
    required this._deactivateDevice,
    NotificationService? notificationService,
  }) : _notificationService =
           notificationService ?? NotificationService.instance,
       super(const NotificationInitial());

  final RegisterDevice _registerDevice;
  final DeactivateDevice _deactivateDevice;
  final NotificationService _notificationService;

  StreamSubscription<String>? _tokenSubscription;
  AppUser? _user;
  AppRole? _appRole;
  String? _registeredToken;

  Future<void> start({required AppUser user, required AppRole appRole}) async {
    _user = user;
    _appRole = appRole;
    await _tokenSubscription?.cancel();
    _tokenSubscription = _notificationService.onToken.listen(_registerToken);
    if (_notificationService.isInitialized &&
        !_notificationService.permissionGranted) {
      emit(const NotificationPermissionDenied());
    }
    final token = _notificationService.latestToken;
    if (token != null) await _registerToken(token);
  }

  Future<void> enableNotifications() async {
    final granted = await _notificationService.requestPermissionAndRegister();
    if (!granted) {
      emit(const NotificationPermissionDenied());
      return;
    }
    if (_notificationService.isInitialized &&
        !_notificationService.permissionGranted) {
      emit(const NotificationPermissionDenied());
    }
    final token = _notificationService.latestToken;
    if (token != null) await _registerToken(token);
  }

  Future<void> openNotificationSettings() {
    return _notificationService.openNotificationSettings();
  }

  Future<void> stop() async {
    await _tokenSubscription?.cancel();
    _tokenSubscription = null;
    final token = _registeredToken ?? _notificationService.latestToken;
    if (token != null) await _deactivateDevice(token);
    _user = null;
    _appRole = null;
    _registeredToken = null;
    emit(const NotificationInitial());
  }

  Future<void> _registerToken(String token) async {
    final user = _user;
    final appRole = _appRole;
    if (user == null || appRole == null || token.isEmpty) return;

    final result = await _registerDevice(
      DeviceRegistration(
        userId: user.id,
        fcmToken: token,
        platform: kIsWeb ? 'web' : defaultTargetPlatform.name,
        appRole: appRole.name,
      ),
    );
    result.fold(
      onSuccess: (_) {
        _registeredToken = token;
        emit(const NotificationRegistered());
      },
      onFailure: (failure) => emit(NotificationError(failure)),
    );
  }

  @override
  Future<void> close() async {
    await _tokenSubscription?.cancel();
    return super.close();
  }
}
