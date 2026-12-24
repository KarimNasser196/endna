import 'package:equatable/equatable.dart';

class DeviceRegistration extends Equatable {
  const DeviceRegistration({
    required this.userId,
    required this.fcmToken,
    required this.platform,
    required this.appRole,
  });

  final String userId;
  final String fcmToken;
  final String platform;
  final String appRole;

  @override
  List<Object?> get props => [userId, fcmToken, platform, appRole];
}
