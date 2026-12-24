import 'package:equatable/equatable.dart';

enum UserRole {
  customer('customer', 'عميل'),
  restaurantOwner('restaurant_owner', 'صاحب مطعم'),
  admin('admin', 'أدمن');

  const UserRole(this.databaseValue, this.label);
  final String databaseValue;
  final String label;

  static UserRole fromDatabase(String? value) => switch (value) {
    'restaurant_owner' => UserRole.restaurantOwner,
    'admin' => UserRole.admin,
    _ => UserRole.customer,
  };
}

class AppUser extends Equatable {
  const AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.phone,
    this.restaurantId,
    this.isActive = true,
  });

  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final UserRole role;
  final String? restaurantId;
  final bool isActive;

  @override
  List<Object?> get props => [id, email, role, restaurantId, isActive];
}
