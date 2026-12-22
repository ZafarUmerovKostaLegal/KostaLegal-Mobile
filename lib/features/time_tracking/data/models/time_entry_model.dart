import '../../domain/entities/time_entry.dart';

class TimeEntryModel {
  const TimeEntryModel({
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

  factory TimeEntryModel.fromJson(Map<String, dynamic> json) {
    final duration = _readDurationSeconds(json);
    final voidedAt = _str(json, const ['voided_at', 'voidedAt']);
    final isVoided =
        voidedAt != null ||
        json['is_voided'] == true ||
        json['isVoided'] == true;

    return TimeEntryModel(
      id: _str(json, const ['id']) ?? '',
      authUserId: _int(json, const ['auth_user_id', 'authUserId']) ?? 0,
      workDate: (_str(json, const ['work_date', 'workDate']) ?? '').length >= 10
          ? (_str(json, const ['work_date', 'workDate'])!.substring(0, 10))
          : '',
      durationSeconds: duration,
      isBillable: json['is_billable'] == true || json['isBillable'] == true,
      projectId: _str(json, const ['project_id', 'projectId']),
      projectName: _str(json, const ['project_name', 'projectName']),
      clientId: _str(json, const ['client_id', 'clientId']),
      clientName: _str(json, const ['client_name', 'clientName']),
      taskId: _str(json, const ['task_id', 'taskId']),
      description: _str(json, const ['description']),
      isVoided: isVoided,
      createdAt: _str(json, const ['created_at', 'createdAt']),
      updatedAt: _str(json, const ['updated_at', 'updatedAt']),
    );
  }

  TimeEntry toEntity() => TimeEntry(
    id: id,
    authUserId: authUserId,
    workDate: workDate,
    durationSeconds: durationSeconds,
    isBillable: isBillable,
    projectId: projectId,
    projectName: projectName,
    clientId: clientId,
    clientName: clientName,
    taskId: taskId,
    description: description,
    isVoided: isVoided,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  static int _readDurationSeconds(Map<String, dynamic> json) {
    final ds = json['duration_seconds'] ?? json['durationSeconds'];
    if (ds is int) return ds;
    if (ds is num) return ds.round();
    if (ds is String) {
      final n = int.tryParse(ds);
      if (n != null) return n;
    }
    final hours = json['hours'];
    if (hours is num) return (hours * 3600).round();
    if (hours is String) {
      final h = double.tryParse(hours.replaceAll(',', '.'));
      if (h != null) return (h * 3600).round();
    }
    return 0;
  }

  static String? _str(Map<String, dynamic> json, List<String> keys) {
    for (final k in keys) {
      final v = json[k];
      if (v == null) continue;
      final s = v.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  static int? _int(Map<String, dynamic> json, List<String> keys) {
    for (final k in keys) {
      final v = json[k];
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) {
        final n = int.tryParse(v);
        if (n != null) return n;
      }
    }
    return null;
  }
}
