import '../../../../core/error/api_result.dart';
import '../entities/customer_address.dart';
import '../repositories/address_repository.dart';

class GetAddresses {
  const GetAddresses(this._repository);
  final AddressRepository _repository;
  Future<ApiResult<List<CustomerAddress>>> call() => _repository.getAddresses();
}

class SaveAddress {
  const SaveAddress(this._repository);
  final AddressRepository _repository;
  Future<ApiResult<CustomerAddress>> call(CustomerAddress address) =>
      _repository.saveAddress(address);
}

class DeleteAddress {
  const DeleteAddress(this._repository);
  final AddressRepository _repository;
  Future<ApiResult<void>> call(String id) => _repository.deleteAddress(id);
}
