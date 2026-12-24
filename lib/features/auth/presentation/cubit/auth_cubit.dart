import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/usecases/auth_usecases.dart';

sealed class AuthState {
  const AuthState();
}

final class AuthInitial extends AuthState {
  const AuthInitial();
}

final class AuthLoading extends AuthState {
  const AuthLoading();
}

final class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.user);
  final AppUser user;
}

final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated([this.failure]);
  final Failure? failure;
}

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({
    required this._getCurrentUser,
    required this._signIn,
    required this._signUp,
    required this._signOut,
    required this._resetPassword,
    required this._updatePassword,
    required this._signInWithGoogle,
    required this._updateProfile,
    required this._requestAccountDeletion,
  }) : super(const AuthInitial());

  final GetCurrentUser _getCurrentUser;
  final SignIn _signIn;
  final SignUp _signUp;
  final SignOut _signOut;
  final ResetPassword _resetPassword;
  final UpdatePassword _updatePassword;
  final SignInWithGoogle _signInWithGoogle;
  final UpdateProfile _updateProfile;
  final RequestAccountDeletion _requestAccountDeletion;

  AppUser? get currentUser => switch (state) {
    AuthAuthenticated(:final user) => user,
    _ => null,
  };

  Future<void> load() async {
    emit(const AuthLoading());
    final result = await _getCurrentUser();
    result.fold(
      onSuccess: (user) => emit(
        user == null ? const AuthUnauthenticated() : AuthAuthenticated(user),
      ),
      onFailure: (failure) => emit(AuthUnauthenticated(failure)),
    );
  }

  Future<bool> signIn({required String email, required String password}) async {
    emit(const AuthLoading());
    final result = await _signIn(email: email, password: password);
    return result.fold(
      onSuccess: (user) {
        emit(AuthAuthenticated(user));
        return true;
      },
      onFailure: (failure) {
        emit(AuthUnauthenticated(failure));
        return false;
      },
    );
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
  }) async {
    emit(const AuthLoading());
    final result = await _signUp(
      email: email,
      password: password,
      fullName: fullName,
      phone: phone,
    );
    return result.fold(
      onSuccess: (user) {
        emit(AuthAuthenticated(user));
        return true;
      },
      onFailure: (failure) {
        emit(AuthUnauthenticated(failure));
        return false;
      },
    );
  }

  Future<void> refresh() async {
    final result = await _getCurrentUser();
    result.fold(
      onSuccess: (user) => emit(
        user == null ? const AuthUnauthenticated() : AuthAuthenticated(user),
      ),
      onFailure: (_) {},
    );
  }

  Future<Failure?> signInWithGoogle() async {
    final result = await _signInWithGoogle();
    return result.failureOrNull;
  }

  Future<Failure?> updateProfile({
    required String fullName,
    required String phone,
  }) async {
    final result = await _updateProfile(fullName: fullName, phone: phone);
    return result.fold(
      onSuccess: (user) {
        emit(AuthAuthenticated(user));
        return null;
      },
      onFailure: (failure) => failure,
    );
  }

  Future<Failure?> requestAccountDeletion(String? reason) async {
    final result = await _requestAccountDeletion(reason);
    return result.failureOrNull;
  }

  Future<void> signOut() async {
    emit(const AuthLoading());
    await _signOut();
    emit(const AuthUnauthenticated());
  }

  Future<Failure?> resetPassword(String email) async {
    final result = await _resetPassword(email);
    return result.failureOrNull;
  }

  Future<Failure?> updatePassword(String password) async {
    final result = await _updatePassword(password);
    return result.failureOrNull;
  }
}
