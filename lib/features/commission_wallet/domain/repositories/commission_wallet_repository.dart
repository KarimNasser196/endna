import '../../../../core/error/api_result.dart';
import '../entities/commission_wallet.dart';

abstract interface class CommissionWalletRepository {
  Future<ApiResult<CommissionWallet>> getWallet(String restaurantId);

  Future<ApiResult<CommissionWallet>> requestTopup({
    required String restaurantId,
    required int amountPiasters,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
  });
}
