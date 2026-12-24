import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/admin_snapshot.dart';
import '../../domain/usecases/admin_operation_usecases.dart';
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
  AdminCubit({
    required this._getAdminSnapshot,
    required this._reviewTopup,
    required this._adjustBalance,
    required this._setRestaurantStatus,
    required this._reviewOffer,
    required this._resolveFailedDelivery,
    required this._updateComplaint,
    required this._setReviewHidden,
  }) : super(const AdminInitial());

  final GetAdminSnapshot _getAdminSnapshot;
  final ReviewTopup _reviewTopup;
  final AdjustCommissionBalance _adjustBalance;
  final SetRestaurantStatus _setRestaurantStatus;
  final ReviewOffer _reviewOffer;
  final ResolveFailedDelivery _resolveFailedDelivery;
  final UpdateComplaint _updateComplaint;
  final SetReviewHidden _setReviewHidden;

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

  Future<Failure?> reviewTopup({
    required String id,
    required bool approve,
    String? rejectionReason,
  }) => _run(
    () => _reviewTopup(
      id: id,
      approve: approve,
      rejectionReason: rejectionReason,
    ),
  );

  Future<Failure?> adjustBalance({
    required String restaurantId,
    required int amountDeltaPiasters,
    required String reason,
  }) => _run(
    () => _adjustBalance(
      restaurantId: restaurantId,
      amountDeltaPiasters: amountDeltaPiasters,
      reason: reason,
    ),
  );

  Future<Failure?> setRestaurantStatus({
    required String restaurantId,
    required String status,
    required int commissionRateBps,
  }) => _run(
    () => _setRestaurantStatus(
      restaurantId: restaurantId,
      status: status,
      commissionRateBps: commissionRateBps,
    ),
  );

  Future<Failure?> reviewOffer({required String id, required bool approve}) =>
      _run(() => _reviewOffer(id: id, approve: approve));

  Future<Failure?> resolveFailedDelivery({
    required String orderId,
    required bool captureCommission,
    required bool refundCustomer,
    required String reason,
  }) => _run(
    () => _resolveFailedDelivery(
      orderId: orderId,
      captureCommission: captureCommission,
      refundCustomer: refundCustomer,
      reason: reason,
    ),
  );

  Future<Failure?> updateComplaint({
    required String id,
    required String status,
  }) => _run(() => _updateComplaint(id: id, status: status));

  Future<Failure?> setReviewHidden({
    required String id,
    required bool hidden,
  }) => _run(() => _setReviewHidden(id: id, hidden: hidden));

  Future<Failure?> _run(Future<dynamic> Function() action) async {
    final result = await action();
    if (result.isFailure) return result.failureOrNull;
    await load(silent: true);
    return null;
  }
}
