import '../../domain/entities/customer_address.dart';

abstract interface class AddressDataSource {
  Future<List<CustomerAddress>> fetchAddresses();
  Future<CustomerAddress> saveAddress(CustomerAddress address);
  Future<void> deleteAddress(String id);
}
