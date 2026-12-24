import '../../../../core/error/api_result.dart';
import '../../../../core/data/supabase_helpers.dart';
import '../../domain/entities/commission_wallet.dart';
import '../../domain/repositories/commission_wallet_repository.dart';
import '../datasources/commission_wallet_datasource.dart';

class CommissionWalletRepositoryImpl implements CommissionWalletRepository {
  const CommissionWalletRepositoryImpl(this._dataSource);

  final CommissionWalletDataSource _dataSource;

  @override
  Future<ApiResult<CommissionWallet>> getWallet(String restaurantId) async {
    try {
      return ApiSuccess(await _dataSource.fetchWallet(restaurantId));
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<CommissionWallet>> requestTopup({
    required String restaurantId,
    required int amountPiasters,
    required String senderWalletNumber,
    required String transactionReference,
    String? receiptPath,
  }) async {
    try {
      return ApiSuccess(
        await _dataSource.requestTopup(
          restaurantId: restaurantId,
          amountPiasters: amountPiasters,
          senderWalletNumber: senderWalletNumber,
          transactionReference: transactionReference,
          receiptPath: receiptPath,
        ),
      );
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }
}
