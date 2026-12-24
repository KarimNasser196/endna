import '../../../../core/error/api_result.dart';
import '../entities/app_user.dart';
import '../repositories/auth_repository.dart';

class GetCurrentUser {
  const GetCurrentUser(this._repository);
  final AuthRepository _repository;
  Future<ApiResult<AppUser?>> call() => _repository.getCurrentUser();
}

class SignIn {
  const SignIn(this._repository);
  final AuthRepository _repository;
  Future<ApiResult<AppUser>> call({
    required String email,
    required String password,
  }) => _repository.signIn(email: email, password: password);
}

class SignUp {
  const SignUp(this._repository);
  final AuthRepository _repository;
  Future<ApiResult<AppUser>> call({
    required String email,
    required String password,
    required String fullName,
    required String phone,
  }) => _repository.signUp(
    email: email,
    password: password,
    fullName: fullName,
    phone: phone,
  );
}

class SignOut {
  const SignOut(this._repository);
  final AuthRepository _repository;
  Future<ApiResult<void>> call() => _repository.signOut();
}

class ResetPassword {
  const ResetPassword(this._repository);
  final AuthRepository _repository;
  Future<ApiResult<void>> call(String email) =>
      _repository.resetPassword(email);
}

class UpdatePassword {
  const UpdatePassword(this._repository);
  final AuthRepository _repository;
  Future<ApiResult<void>> call(String password) =>
      _repository.updatePassword(password);
}

class SignInWithGoogle {
  const SignInWithGoogle(this._repository);
  final AuthRepository _repository;
  Future<ApiResult<void>> call() => _repository.signInWithGoogle();
}

class UpdateProfile {
  const UpdateProfile(this._repository);
  final AuthRepository _repository;
  Future<ApiResult<AppUser>> call({
    required String fullName,
    required String phone,
  }) => _repository.updateProfile(fullName: fullName, phone: phone);
}

class RequestAccountDeletion {
  const RequestAccountDeletion(this._repository);
  final AuthRepository _repository;
  Future<ApiResult<void>> call(String? reason) =>
      _repository.requestAccountDeletion(reason);
}
