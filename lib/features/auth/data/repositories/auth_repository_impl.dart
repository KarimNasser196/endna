import '../../../../core/data/supabase_helpers.dart';
import '../../../../core/error/api_result.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/supabase_auth_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._dataSource);
  final AuthDataSource _dataSource;

  @override
  Future<ApiResult<AppUser?>> getCurrentUser() async {
    try {
      return ApiSuccess(await _dataSource.fetchCurrentUser());
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<AppUser>> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return ApiSuccess(
        await _dataSource.signIn(email: email, password: password),
      );
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<AppUser>> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
  }) async {
    try {
      return ApiSuccess(
        await _dataSource.signUp(
          email: email,
          password: password,
          fullName: fullName,
          phone: phone,
        ),
      );
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> signOut() async {
    try {
      await _dataSource.signOut();
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> resetPassword(String email) async {
    try {
      await _dataSource.resetPassword(email);
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> updatePassword(String password) async {
    try {
      await _dataSource.updatePassword(password);
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> signInWithGoogle() async {
    try {
      await _dataSource.signInWithGoogle();
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<AppUser>> updateProfile({
    required String fullName,
    required String phone,
  }) async {
    try {
      return ApiSuccess(
        await _dataSource.updateProfile(fullName: fullName, phone: phone),
      );
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> requestAccountDeletion(String? reason) async {
    try {
      await _dataSource.requestAccountDeletion(reason);
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }
}
