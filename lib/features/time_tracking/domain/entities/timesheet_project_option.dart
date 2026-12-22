import 'package:equatable/equatable.dart';

class TimesheetProjectOption extends Equatable {
  const TimesheetProjectOption({
    required this.id,
    required this.name,
    required this.clientName,
    required this.clientId,
    this.currency = 'USD',
    this.isClosed = false,
    this.isArchived = false,
    this.isPaused = false,
  });

  final String id;
  final String name;
  final String clientName;
  final String clientId;
  final String currency;
  final bool isClosed;
  final bool isArchived;
  final bool isPaused;

  String get label => clientName.isEmpty ? name : '$clientName · $name';

  @override
  List<Object?> get props => [id, name, clientId, isClosed];
}

class WeeklySubmission extends Equatable {
  const WeeklySubmission({
    required this.authUserId,
    required this.weekStart,
    required this.weekEnd,
    required this.status,
    this.created = false,
  });

  final int authUserId;
  final String weekStart;
  final String weekEnd;
  final String status;
  final bool created;

  bool get isSubmitted =>
      status.toLowerCase() == 'submitted' || status.toLowerCase() == 'approved';

  @override
  List<Object?> get props => [authUserId, weekStart, weekEnd, status, created];
}
