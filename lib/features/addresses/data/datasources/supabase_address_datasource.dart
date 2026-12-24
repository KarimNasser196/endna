import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/supabase_helpers.dart';
import '../../domain/entities/customer_address.dart';
import 'address_datasource.dart';

class SupabaseAddressDataSource implements AddressDataSource {
  const SupabaseAddressDataSource(this._client);
  final SupabaseClient _client;

  @override
  Future<List<CustomerAddress>> fetchAddresses() async {
    final user = _client.auth.currentUser;
    if (user == null) return const [];
    final rows = await _client
        .from('customer_addresses')
        .select()
        .eq('customer_id', user.id)
        .order('is_default', ascending: false)
        .order('updated_at', ascending: false);
    return rows.map(_fromRow).toList();
  }

  @override
  Future<CustomerAddress> saveAddress(CustomerAddress address) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('AUTH_REQUIRED');
    final values = {
      'customer_id': user.id,
      'label': address.label.trim(),
      'recipient_name': address.recipientName.trim(),
      'phone': address.phone.trim(),
      'area_name': address.areaName.trim(),
      'address': address.address.trim(),
      'landmark': _emptyToNull(address.landmark),
      'delivery_note': _emptyToNull(address.deliveryNote),
      'latitude': address.latitude,
      'longitude': address.longitude,
      'is_default': address.isDefault,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    final row = address.id == null
        ? await _client
              .from('customer_addresses')
              .insert(values)
              .select()
              .single()
        : await _client
              .from('customer_addresses')
              .update(values)
              .eq('id', address.id!)
              .eq('customer_id', user.id)
              .select()
              .single();
    return _fromRow(row);
  }

  @override
  Future<void> deleteAddress(String id) async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    await _client
        .from('customer_addresses')
        .delete()
        .eq('id', id)
        .eq('customer_id', user.id);
  }

  CustomerAddress _fromRow(Map<String, dynamic> row) {
    return CustomerAddress(
      id: rowString(row, 'id'),
      label: rowString(row, 'label'),
      recipientName: rowString(row, 'recipient_name'),
      phone: rowString(row, 'phone'),
      areaName: rowString(row, 'area_name'),
      address: rowString(row, 'address'),
      landmark: rowNullableString(row, 'landmark'),
      deliveryNote: rowNullableString(row, 'delivery_note'),
      latitude: rowNullableDouble(row, 'latitude'),
      longitude: rowNullableDouble(row, 'longitude'),
      isDefault: rowBool(row, 'is_default'),
    );
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
