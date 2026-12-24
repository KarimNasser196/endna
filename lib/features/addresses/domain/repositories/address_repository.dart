import '../../../../core/error/api_result.dart';
import '../entities/customer_address.dart';

abstract interface class AddressRepository {
  Future<ApiResult<List<CustomerAddress>>> getAddresses();
  Future<ApiResult<CustomerAddress>> saveAddress(CustomerAddress address);
  Future<ApiResult<void>> deleteAddress(String id);
}
