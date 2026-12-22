import '../../domain/entities/user.dart';

class UserModel extends User {
  const UserModel({
    required super.id,
    required super.email,
    required super.displayName,
    super.role,
    super.position,
    super.timeTrackingRole,
    super.permissions,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as int,
      email: json['email'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      role: json['role'] as String?,
      position: json['position'] as String?,
      timeTrackingRole: json['time_tracking_role'] as String?,
      permissions: (json['permissions'] as Map<String, dynamic>?) ?? const {},
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'display_name': displayName,
      'role': role,
      'position': position,
      'time_tracking_role': timeTrackingRole,
      'permissions': permissions,
    };
  }
}
