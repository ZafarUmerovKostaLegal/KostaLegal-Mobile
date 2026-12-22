import 'package:equatable/equatable.dart';

class WorkdaySettings extends Equatable {
  const WorkdaySettings({
    this.startTime = '09:00',
    this.endTime = '18:00',
    this.lateMinutes = 15,
    this.dailyHours = 8,
  });

  final String startTime;
  final String endTime;
  final int lateMinutes;
  final double dailyHours;

  static const defaults = WorkdaySettings();

  @override
  List<Object?> get props => [startTime, endTime, lateMinutes, dailyHours];

  WorkdaySettings copyWith({
    String? startTime,
    String? endTime,
    int? lateMinutes,
    double? dailyHours,
  }) {
    return WorkdaySettings(
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      lateMinutes: lateMinutes ?? this.lateMinutes,
      dailyHours: dailyHours ?? this.dailyHours,
    );
  }
}
