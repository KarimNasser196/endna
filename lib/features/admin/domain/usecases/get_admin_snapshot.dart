import '../../../../core/error/api_result.dart';
import '../../../catalog/domain/repositories/catalog_repository.dart';
import '../../../commission_wallet/domain/repositories/commission_wallet_repository.dart';
import '../../../orders/domain/repositories/order_repository.dart';
import '../entities/admin_snapshot.dart';
import '../repositories/admin_operations_repository.dart';

class GetAdminSnapshot {
  const GetAdminSnapshot({
    required this._catalogRepository,
    required this._orderRepository,
    required this._walletRepository,
    required this._operationsRepository,
  });

  final CatalogRepository _catalogRepository;
  final OrderRepository _orderRepository;
  final CommissionWalletRepository _walletRepository;
  final AdminOperationsRepository _operationsRepository;

  Future<ApiResult<AdminSnapshot>> call() async {
    final catalogResult = await _catalogRepository.getCatalog();
    if (catalogResult.isFailure) {
      return ApiFailure(catalogResult.failureOrNull!);
    }

    final ordersResult = await _orderRepository.getOrders();
    if (ordersResult.isFailure) {
      return ApiFailure(ordersResult.failureOrNull!);
    }

    final walletResult = await _walletRepository.getWallet('');
    if (walletResult.isFailure) {
      return ApiFailure(walletResult.failureOrNull!);
    }

    final operationsResult = await _operationsRepository.getOperations();
    if (operationsResult.isFailure) {
      return ApiFailure(operationsResult.failureOrNull!);
    }
    return ApiSuccess(
      AdminSnapshot(
        catalog: catalogResult.dataOrNull!,
        orders: ordersResult.dataOrNull!,
        wallet: walletResult.dataOrNull!,
        operations: operationsResult.dataOrNull!,
      ),
    );
  }
}
