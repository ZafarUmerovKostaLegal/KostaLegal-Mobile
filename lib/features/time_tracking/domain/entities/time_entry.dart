import 'package:equatable/equatable.dart';

import '../timesheet_description.dart';

class TimeEntry extends Equatable {
  const TimeEntry({
    required this.id,
    required this.authUserId,
    required this.workDate,
    required this.durationSeconds,
    required this.isBillable,
    this.projectId,
    this.projectName,
    this.clientId,
    this.clientName,
    this.taskId,
    this.description,
    this.isVoided = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final int authUserId;
  final String workDate;
  final int durationSeconds;
  final bool isBillable;
  final String? projectId;
  final String? projectName;
  final String? clientId;
  final String? clientName;
  final String? taskId;
  final String? description;
  final bool isVoided;
  final String? createdAt;
  final String? updatedAt;

  double get hours => durationSeconds / 3600.0;

  String get titleLine {
    final parsed = TimesheetDescription.parse(description);
    if (parsed.task.isNotEmpty) return parsed.task;
    if (parsed.notes.isNotEmpty) return parsed.notes.split('\n').first.trim();
    if (projectName?.trim().isNotEmpty == true) return projectName!.trim();
    return 'Без описания';
  }

  String get notesLine => TimesheetDescription.parse(description).notes;

  String get taskLabel => TimesheetDescription.parse(description).task;

  String get formattedDuration {
    final h = durationSeconds ~/ 3600;
    final m = (durationSeconds % 3600) ~/ 60;
    if (h > 0) return '$hч ${m.toString().padLeft(2, '0')}м';
    return '$mм';
  }

  @override
  List<Object?> get props => [
    id,
    authUserId,
    workDate,
    durationSeconds,
    isBillable,
    projectId,
    taskId,
    description,
    isVoided,
  ];
}

class CreateTimeEntryParams extends Equatable {
  const CreateTimeEntryParams({
    required this.workDate,
    required this.durationSeconds,
    this.isBillable = true,
    this.projectId,
    this.taskId,
    this.description,
  });

  final String workDate;
  final int durationSeconds;
  final bool isBillable;
  final String? projectId;
  final String? taskId;
  final String? description;

  @override
  List<Object?> get props => [
    workDate,
    durationSeconds,
    isBillable,
    projectId,
    taskId,
    description,
  ];
}

class PatchTimeEntryParams extends Equatable {
  const PatchTimeEntryParams({
    required this.entryId,
    this.workDate,
    this.durationSeconds,
    this.isBillable,
    this.projectId,
    this.taskId,
    this.description,
  });

  final String entryId;
  final String? workDate;
  final int? durationSeconds;
  final bool? isBillable;
  final String? projectId;
  final String? taskId;
  final String? description;

  @override
  List<Object?> get props => [
    entryId,
    workDate,
    durationSeconds,
    isBillable,
    projectId,
    taskId,
    description,
  ];
}

class RunningTimer extends Equatable {
  const RunningTimer({
    required this.draftOrEntryId,
    required this.startedAt,
    required this.workDate,
    this.baseDurationSeconds = 0,
    this.projectId,
    this.projectName,
    this.taskId,
    this.description,
    this.isBillable = true,
    this.isPaused = false,
  });

  final String draftOrEntryId;
  final DateTime startedAt;
  final String workDate;
  final int baseDurationSeconds;
  final String? projectId;
  final String? projectName;
  final String? taskId;
  final String? description;
  final bool isBillable;
  final bool isPaused;

  bool get isDraft => draftOrEntryId.startsWith('te_');

  String get titleLine {
    final parsed = TimesheetDescription.parse(description);
    if (parsed.task.isNotEmpty) return parsed.task;
    if (parsed.notes.isNotEmpty) return parsed.notes.split('\n').first.trim();
    if (projectName?.trim().isNotEmpty == true) return projectName!.trim();
    return 'Таймер';
  }

  String get subtitleLine {
    final project = projectName?.trim() ?? '';
    if (project.isNotEmpty) return project;
    return '';
  }

  int elapsedSeconds([DateTime? now]) {
    if (isPaused) return baseDurationSeconds < 0 ? 0 : baseDurationSeconds;
    final n = now ?? DateTime.now();
    final running = n.difference(startedAt).inSeconds;
    return baseDurationSeconds + (running < 0 ? 0 : running);
  }

  RunningTimer copyWith({
    DateTime? startedAt,
    int? baseDurationSeconds,
    String? projectId,
    String? projectName,
    String? taskId,
    String? description,
    bool? isBillable,
    bool? isPaused,
  }) => RunningTimer(
    draftOrEntryId: draftOrEntryId,
    startedAt: startedAt ?? this.startedAt,
    workDate: workDate,
    baseDurationSeconds: baseDurationSeconds ?? this.baseDurationSeconds,
    projectId: projectId ?? this.projectId,
    projectName: projectName ?? this.projectName,
    taskId: taskId ?? this.taskId,
    description: description ?? this.description,
    isBillable: isBillable ?? this.isBillable,
    isPaused: isPaused ?? this.isPaused,
  );

  @override
  List<Object?> get props => [
    draftOrEntryId,
    startedAt,
    workDate,
    baseDurationSeconds,
    projectId,
    projectName,
    taskId,
    description,
    isBillable,
    isPaused,
  ];
}
