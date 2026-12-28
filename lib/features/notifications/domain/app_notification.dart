import 'package:equatable/equatable.dart';

class AppNotification extends Equatable {
  const AppNotification({
    required this.uuid,
    required this.title,
    this.description = '',
    this.type = 'general',
    this.recipientId,
    this.createdAt,
    this.archived = false,
    this.photoPath,
  });

  final String uuid;
  final String title;
  final String description;
  final String type;
  final int? recipientId;
  final DateTime? createdAt;
  final bool archived;
  final String? photoPath;

  bool get personal => recipientId != null;

  @override
  List<Object?> get props => [
    uuid,
    title,
    description,
    type,
    recipientId,
    createdAt,
    archived,
    photoPath,
  ];
}
