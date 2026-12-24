import '../../../../core/data/supabase_helpers.dart';
import '../../../../core/error/api_result.dart';
import '../../domain/entities/device_registration.dart';
import '../../domain/repositories/notification_repository.dart';
import '../datasources/supabase_notification_datasource.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  const NotificationRepositoryImpl(this._dataSource);

  final NotificationDataSource _dataSource;

  @override
  Future<ApiResult<void>> registerDevice(
    DeviceRegistration registration,
  ) async {
    try {
      await _dataSource.registerDevice(registration);
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> deactivateDevice(String fcmToken) async {
    try {
      await _dataSource.deactivateDevice(fcmToken);
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }
}
