import '../../domain/entities/commission_wallet.dart';

abstract interface class CommissionWalletDataSource {
  Future<CommissionWallet> fetchWallet(String restaurantId);

  Future<CommissionWallet> requestTopup({
    required String restaurantId,
    required int amountPiasters,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
  });
}
