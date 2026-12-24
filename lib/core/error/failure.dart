sealed class Failure {
  const Failure(this.message, {this.code});

  final String message;
  final String? code;
}

final class NetworkFailure extends Failure {
  const NetworkFailure({
    String message = 'مفيش اتصال بالإنترنت. جرّب تاني.',
    String? code,
  }) : super(message, code: code);
}

final class ServerFailure extends Failure {
  const ServerFailure({
    String message = 'حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.',
    String? code,
  }) : super(message, code: code);
}

final class AuthFailure extends Failure {
  const AuthFailure({
    String message = 'محتاج تسجل دخول عشان تكمل.',
    String? code,
  }) : super(message, code: code);
}

final class PermissionFailure extends Failure {
  const PermissionFailure({
    String message = 'مش مسموح لك تعمل الإجراء ده.',
    String? code,
  }) : super(message, code: code);
}

final class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {super.code});
}

final class UnknownFailure extends Failure {
  const UnknownFailure({
    String message = 'حصلت مشكلة غير متوقعة. جرّب تاني.',
    String? code,
  }) : super(message, code: code);
}
