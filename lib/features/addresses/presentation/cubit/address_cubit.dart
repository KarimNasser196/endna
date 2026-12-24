import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/customer_address.dart';
import '../../domain/usecases/address_usecases.dart';

sealed class AddressState {
  const AddressState();
}

final class AddressInitial extends AddressState {
  const AddressInitial();
}

final class AddressLoading extends AddressState {
  const AddressLoading();
}

final class AddressLoaded extends AddressState {
  const AddressLoaded(this.addresses, {this.selectedAddressId});
  final List<CustomerAddress> addresses;
  final String? selectedAddressId;
  CustomerAddress? get defaultAddress =>
      addresses.where((address) => address.isDefault).firstOrNull ??
      addresses.firstOrNull;
  CustomerAddress? get selectedAddress =>
      addresses
          .where((address) => address.id == selectedAddressId)
          .firstOrNull ??
      defaultAddress;
}

final class AddressError extends AddressState {
  const AddressError(this.failure);
  final Failure failure;
}

class AddressCubit extends Cubit<AddressState> {
  AddressCubit({
    required this._getAddresses,
    required this._saveAddress,
    required this._deleteAddress,
  }) : super(const AddressInitial());

  final GetAddresses _getAddresses;
  final SaveAddress _saveAddress;
  final DeleteAddress _deleteAddress;

  Future<void> load({bool silent = false}) async {
    if (!silent) emit(const AddressLoading());
    final result = await _getAddresses();
    final previousSelectedId = switch (state) {
      AddressLoaded(:final selectedAddressId) => selectedAddressId,
      _ => null,
    };
    result.fold(
      onSuccess: (addresses) =>
          emit(AddressLoaded(addresses, selectedAddressId: previousSelectedId)),
      onFailure: (failure) {
        if (!silent || state is AddressInitial) emit(AddressError(failure));
      },
    );
  }

  Future<CustomerAddress?> save(CustomerAddress address) async {
    final result = await _saveAddress(address);
    return result.fold(
      onSuccess: (saved) async {
        await load(silent: true);
        select(saved.id);
        return saved;
      },
      onFailure: (failure) {
        emit(AddressError(failure));
        return null;
      },
    );
  }

  void select(String? id) {
    final current = state;
    if (current is AddressLoaded) {
      emit(AddressLoaded(current.addresses, selectedAddressId: id));
    }
  }

  CustomerAddress? get selectedAddress => switch (state) {
    AddressLoaded(:final selectedAddress) => selectedAddress,
    _ => null,
  };

  Future<void> delete(String id) async {
    final result = await _deleteAddress(id);
    result.fold(
      onSuccess: (_) => load(silent: true),
      onFailure: (failure) => emit(AddressError(failure)),
    );
  }
}
