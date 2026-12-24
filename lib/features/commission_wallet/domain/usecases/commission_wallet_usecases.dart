import '../../../../core/error/api_result.dart';
import '../entities/commission_wallet.dart';
import '../repositories/commission_wallet_repository.dart';

class GetCommissionWallet {
  const GetCommissionWallet(this._repository);
  final CommissionWalletRepository _repository;

  Future<ApiResult<CommissionWallet>> call(String restaurantId) {
    return _repository.getWallet(restaurantId);
  }
}

class RequestCommissionTopup {
  const RequestCommissionTopup(this._repository);
  final CommissionWalletRepository _repository;

  Future<ApiResult<CommissionWallet>> call({
    required String restaurantId,
    required int amountPiasters,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
  }) {
    return _repository.requestTopup(
      restaurantId: restaurantId,
      amountPiasters: amountPiasters,
      senderWalletNumber: senderWalletNumber,
      transactionReference: transactionReference,
      receiptPath: receiptPath,
    );
  }
}
