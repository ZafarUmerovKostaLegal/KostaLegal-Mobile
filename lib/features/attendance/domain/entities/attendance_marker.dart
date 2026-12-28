import 'package:equatable/equatable.dart';

class AttendanceMarker extends Equatable {
  const AttendanceMarker({
    required this.date,
    required this.userId,
    required this.late,
    this.arrival,
    this.explanation,
  });

  final String date;
  final int userId;
  final bool late;
  final DateTime? arrival;
  final String? explanation;

  @override
  List<Object?> get props => [date, userId, late, arrival, explanation];
}
