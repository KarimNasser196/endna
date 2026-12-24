import '../../../../core/error/api_result.dart';
import '../entities/app_user.dart';

abstract interface class AuthRepository {
  Future<ApiResult<AppUser?>> getCurrentUser();
  Future<ApiResult<AppUser>> signIn({
    required String email,
    required String password,
  });
  Future<ApiResult<AppUser>> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
  });
  Future<ApiResult<void>> signOut();
  Future<ApiResult<void>> resetPassword(String email);
  Future<ApiResult<void>> updatePassword(String password);
  Future<ApiResult<void>> signInWithGoogle();
  Future<ApiResult<AppUser>> updateProfile({
    required String fullName,
    required String phone,
  });
  Future<ApiResult<void>> requestAccountDeletion(String? reason);
}
