import 'package:endna/core/error/api_result.dart';
import 'package:endna/features/auth/domain/entities/app_user.dart';
import 'package:endna/features/auth/domain/repositories/auth_repository.dart';
import 'package:endna/features/auth/domain/usecases/auth_usecases.dart';
import 'package:endna/features/auth/presentation/auth_page.dart';
import 'package:endna/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<ApiResult<AppUser?>> getCurrentUser() async => const ApiSuccess(null);

  @override
  Future<ApiResult<AppUser>> signIn({
    required String email,
    required String password,
  }) async => const ApiSuccess(
    AppUser(
      id: 'user-1',
      email: 'customer@example.com',
      fullName: 'عميل',
      role: UserRole.customer,
    ),
  );

  @override
  Future<ApiResult<AppUser>> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
  }) => signIn(email: email, password: password);

  @override
  Future<ApiResult<void>> signOut() async => const ApiSuccess(null);

  @override
  Future<ApiResult<void>> resetPassword(String email) async =>
      const ApiSuccess(null);

  @override
  Future<ApiResult<void>> updatePassword(String password) async =>
      const ApiSuccess(null);

  @override
  Future<ApiResult<void>> signInWithGoogle() async => const ApiSuccess(null);

  @override
  Future<ApiResult<AppUser>> updateProfile({
    required String fullName,
    required String phone,
  }) => signIn(email: 'customer@example.com', password: 'password');

  @override
  Future<ApiResult<void>> requestAccountDeletion(String? reason) async =>
      const ApiSuccess(null);
}

void main() {
  testWidgets('auth page shows sign in form', (tester) async {
    final repository = _FakeAuthRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(
          create: (_) => AuthCubit(
            getCurrentUser: GetCurrentUser(repository),
            signIn: SignIn(repository),
            signUp: SignUp(repository),
            signOut: SignOut(repository),
            resetPassword: ResetPassword(repository),
            updatePassword: UpdatePassword(repository),
            signInWithGoogle: SignInWithGoogle(repository),
            updateProfile: UpdateProfile(repository),
            requestAccountDeletion: RequestAccountDeletion(repository),
          ),
          child: const AuthPage(),
        ),
      ),
    );

    expect(find.text('أهلًا بيك في عندنا'), findsOneWidget);
    expect(find.text('الإيميل'), findsOneWidget);
    expect(find.text('تسجيل دخول'), findsOneWidget);
  });
}
