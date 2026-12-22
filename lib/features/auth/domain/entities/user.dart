import 'package:equatable/equatable.dart';

class User extends Equatable {
  const User({
    required this.id,
    required this.email,
    required this.displayName,
    this.role,
    this.position,
    this.timeTrackingRole,
    this.permissions = const {},
  });

  final int id;
  final String email;
  final String displayName;
  final String? role;
  final String? position;
  final String? timeTrackingRole;
  final Map<String, dynamic> permissions;

  @override
  List<Object?> get props => [
    id,
    email,
    displayName,
    role,
    position,
    timeTrackingRole,
    permissions,
  ];
}
