import '../../../../core/data/supabase_helpers.dart';
import '../../../../core/error/api_result.dart';
import '../../domain/entities/customer_address.dart';
import '../../domain/repositories/address_repository.dart';
import '../datasources/address_datasource.dart';

class AddressRepositoryImpl implements AddressRepository {
  const AddressRepositoryImpl(this._dataSource);
  final AddressDataSource _dataSource;

  @override
  Future<ApiResult<List<CustomerAddress>>> getAddresses() async {
    try {
      return ApiSuccess(await _dataSource.fetchAddresses());
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<CustomerAddress>> saveAddress(
    CustomerAddress address,
  ) async {
    try {
      return ApiSuccess(await _dataSource.saveAddress(address));
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }

  @override
  Future<ApiResult<void>> deleteAddress(String id) async {
    try {
      await _dataSource.deleteAddress(id);
      return const ApiSuccess(null);
    } catch (error) {
      return ApiFailure(mapSupabaseFailure(error));
    }
  }
}
