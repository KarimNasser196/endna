import 'package:equatable/equatable.dart';

class CustomerAddress extends Equatable {
  const CustomerAddress({
    this.id,
    required this.label,
    required this.recipientName,
    required this.phone,
    required this.areaName,
    required this.address,
    this.landmark,
    this.deliveryNote,
    this.latitude,
    this.longitude,
    this.isDefault = false,
  });

  final String? id;
  final String label;
  final String recipientName;
  final String phone;
  final String areaName;
  final String address;
  final String? landmark;
  final String? deliveryNote;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  String get displayAddress => [
    areaName,
    address,
    if (landmark != null && landmark!.isNotEmpty) landmark!,
  ].join('، ');

  @override
  List<Object?> get props => [
    id,
    label,
    recipientName,
    phone,
    areaName,
    address,
    landmark,
    deliveryNote,
    latitude,
    longitude,
    isDefault,
  ];
}
