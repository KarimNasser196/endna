import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/commission_wallet.dart';
import '../../domain/usecases/commission_wallet_usecases.dart';

sealed class CommissionWalletState {
  const CommissionWalletState();
}

final class CommissionWalletInitial extends CommissionWalletState {
  const CommissionWalletInitial();
}

final class CommissionWalletLoading extends CommissionWalletState {
  const CommissionWalletLoading();
}

final class CommissionWalletLoaded extends CommissionWalletState {
  const CommissionWalletLoaded(this.wallet);
  final CommissionWallet wallet;
}

final class CommissionWalletError extends CommissionWalletState {
  const CommissionWalletError(this.failure);
  final Failure failure;
}

class CommissionWalletCubit extends Cubit<CommissionWalletState> {
  CommissionWalletCubit({
    required this._getCommissionWallet,
    required this._requestCommissionTopup,
  }) : super(const CommissionWalletInitial());

  final GetCommissionWallet _getCommissionWallet;
  final RequestCommissionTopup _requestCommissionTopup;

  Future<void> load(String restaurantId, {bool silent = false}) async {
    if (!silent) emit(const CommissionWalletLoading());
    final result = await _getCommissionWallet(restaurantId);
    result.fold(
      onSuccess: (wallet) => emit(CommissionWalletLoaded(wallet)),
      onFailure: (failure) {
        if (!silent || state is CommissionWalletInitial) {
          emit(CommissionWalletError(failure));
        }
      },
    );
  }

  Future<bool> requestTopup({
    required String restaurantId,
    required int amountPiasters,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
  }) async {
    final result = await _requestCommissionTopup(
      restaurantId: restaurantId,
      amountPiasters: amountPiasters,
      senderWalletNumber: senderWalletNumber,
      transactionReference: transactionReference,
      receiptPath: receiptPath,
    );
    return result.fold(
      onSuccess: (wallet) {
        emit(CommissionWalletLoaded(wallet));
        return true;
      },
      onFailure: (failure) {
        emit(CommissionWalletError(failure));
        return false;
      },
    );
  }
}
