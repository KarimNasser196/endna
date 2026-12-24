import '../../../../core/error/api_result.dart';
import '../entities/device_registration.dart';

abstract interface class NotificationRepository {
  Future<ApiResult<void>> registerDevice(DeviceRegistration registration);
  Future<ApiResult<void>> deactivateDevice(String fcmToken);
}
