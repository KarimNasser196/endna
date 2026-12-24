import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/admin_snapshot.dart';
import '../../domain/usecases/get_admin_snapshot.dart';

sealed class AdminState {
  const AdminState();
}

final class AdminInitial extends AdminState {
  const AdminInitial();
}

final class AdminLoading extends AdminState {
  const AdminLoading();
}

final class AdminLoaded extends AdminState {
  const AdminLoaded(this.snapshot);
  final AdminSnapshot snapshot;
}

final class AdminError extends AdminState {
  const AdminError(this.failure);
  final Failure failure;
}

class AdminCubit extends Cubit<AdminState> {
  AdminCubit(this._getAdminSnapshot) : super(const AdminInitial());

  final GetAdminSnapshot _getAdminSnapshot;

  Future<void> load({bool silent = false}) async {
    if (!silent) emit(const AdminLoading());
    final result = await _getAdminSnapshot();
    result.fold(
      onSuccess: (snapshot) => emit(AdminLoaded(snapshot)),
      onFailure: (failure) {
        if (!silent || state is AdminInitial) emit(AdminError(failure));
      },
    );
  }
}
