import 'package:equatable/equatable.dart';

class Ticket extends Equatable {
  const Ticket({
    required this.id,
    required this.uuid,
    required this.theme,
    required this.description,
    required this.status,
    required this.createdByUserId,
    required this.category,
    required this.priority,
    required this.isArchived,
    this.attachmentPath,
    this.createdAt,
    this.partnerUserId,
    this.rejectionComment = '',
  });

  final int id;
  final String uuid;
  final String theme;
  final String description;
  final String? attachmentPath;
  final String status;
  final int createdByUserId;
  final DateTime? createdAt;
  final String category;
  final String priority;
  final bool isArchived;
  final int? partnerUserId;
  final String rejectionComment;

  Ticket copyWith({
    String? theme,
    String? description,
    String? status,
    String? category,
    String? priority,
    bool? isArchived,
    int? partnerUserId,
    String? rejectionComment,
  }) {
    return Ticket(
      id: id,
      uuid: uuid,
      theme: theme ?? this.theme,
      description: description ?? this.description,
      attachmentPath: attachmentPath,
      status: status ?? this.status,
      createdByUserId: createdByUserId,
      createdAt: createdAt,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      isArchived: isArchived ?? this.isArchived,
      partnerUserId: partnerUserId ?? this.partnerUserId,
      rejectionComment: rejectionComment ?? this.rejectionComment,
    );
  }

  @override
  List<Object?> get props => [
    id,
    uuid,
    theme,
    description,
    attachmentPath,
    status,
    createdByUserId,
    createdAt,
    category,
    priority,
    isArchived,
    partnerUserId,
    rejectionComment,
  ];
}

class TicketComment extends Equatable {
  const TicketComment({
    required this.id,
    required this.ticketId,
    required this.userId,
    required this.content,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final int ticketId;
  final int userId;
  final String content;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  @override
  List<Object?> get props => [
    id,
    ticketId,
    userId,
    content,
    createdAt,
    updatedAt,
  ];
}

class TicketLookupItem extends Equatable {
  const TicketLookupItem({required this.value, required this.label});

  final String value;
  final String label;

  @override
  List<Object?> get props => [value, label];
}
