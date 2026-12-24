import '../../../../core/error/api_result.dart';
import '../entities/device_registration.dart';
import '../repositories/notification_repository.dart';

class RegisterDevice {
  const RegisterDevice(this._repository);
  final NotificationRepository _repository;

  Future<ApiResult<void>> call(DeviceRegistration registration) =>
      _repository.registerDevice(registration);
}

class DeactivateDevice {
  const DeactivateDevice(this._repository);
  final NotificationRepository _repository;

  Future<ApiResult<void>> call(String fcmToken) =>
      _repository.deactivateDevice(fcmToken);
}
