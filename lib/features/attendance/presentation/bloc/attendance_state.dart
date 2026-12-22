import 'package:equatable/equatable.dart';

import '../../domain/entities/attendance_row.dart';
import '../../domain/entities/attendance_status.dart';
import '../../domain/entities/workday_settings.dart';
import '../../domain/utils/attendance_logic.dart';

enum AttendanceView { summary, days }

enum AttendanceLoad { initial, loading, ready, failure }

class AttendanceState extends Equatable {
  const AttendanceState({
    required this.today,
    required this.dateFrom,
    required this.dateTo,
    required this.anchor,
    this.load = AttendanceLoad.initial,
    this.statusFilter,
    this.selectedKeys = const {},
    this.view = AttendanceView.summary,
    this.rows = const [],
    this.employees = const [],
    this.workdayStart,
    this.settings = WorkdaySettings.defaults,
    this.settingsError,
    this.error,
    this.message,
    this.messageId = 0,
    this.uploadingKeys = const {},
  });

  factory AttendanceState.initial(String today) => AttendanceState(
    today: today,
    dateFrom: today,
    dateTo: today,
    anchor: today,
  );

  final String today;
  final String dateFrom;
  final String dateTo;

  final String anchor;
  final AttendanceLoad load;
  final AttendanceStatus? statusFilter;
  final Set<String> selectedKeys;
  final AttendanceView view;

  final List<AttendanceRow> rows;
  final List<AttendanceEmployee> employees;
  final String? workdayStart;
  final WorkdaySettings settings;
  final String? settingsError;
  final String? error;

  final String? message;
  final int messageId;
  final Set<String> uploadingKeys;

  bool get isPeriod => dateFrom != dateTo;
  bool get loading => load == AttendanceLoad.loading;
  bool get singleEmployee => selectedKeys.length == 1;
  bool get showSummary =>
      isPeriod && view == AttendanceView.summary && !singleEmployee;

  bool isUploading(String key) => uploadingKeys.contains(key);

  List<AttendanceRow> get scopedRows => selectedKeys.isEmpty
      ? rows
      : [
          for (final r in rows)
            if (selectedKeys.contains(personKeyOf(r))) r,
        ];

  List<AttendanceRow> get visibleRows {
    final scoped = scopedRows;
    final filter = statusFilter;
    return sortAttendanceRows(
      filter == null
          ? scoped
          : [
              for (final r in scoped)
                if (statusOf(r) == filter) r,
            ],
    );
  }

  Map<AttendanceStatus, int> get counts {
    final out = {for (final s in AttendanceStatus.values) s: 0};
    for (final r in scopedRows) {
      out[statusOf(r)] = out[statusOf(r)]! + 1;
    }
    return out;
  }

  AttendanceRow? rowByKey(String key) {
    for (final r in rows) {
      if (r.key == key) return r;
    }
    return null;
  }

  AttendanceState copyWith({
    String? today,
    String? dateFrom,
    String? dateTo,
    String? anchor,
    AttendanceLoad? load,
    AttendanceStatus? statusFilter,
    bool clearStatusFilter = false,
    Set<String>? selectedKeys,
    AttendanceView? view,
    List<AttendanceRow>? rows,
    List<AttendanceEmployee>? employees,
    String? workdayStart,
    WorkdaySettings? settings,
    String? settingsError,
    bool clearSettingsError = false,
    String? error,
    bool clearError = false,
    String? message,
    Set<String>? uploadingKeys,
  }) {
    return AttendanceState(
      today: today ?? this.today,
      dateFrom: dateFrom ?? this.dateFrom,
      dateTo: dateTo ?? this.dateTo,
      anchor: anchor ?? this.anchor,
      load: load ?? this.load,
      statusFilter: clearStatusFilter
          ? null
          : statusFilter ?? this.statusFilter,
      selectedKeys: selectedKeys ?? this.selectedKeys,
      view: view ?? this.view,
      rows: rows ?? this.rows,
      employees: employees ?? this.employees,
      workdayStart: workdayStart ?? this.workdayStart,
      settings: settings ?? this.settings,
      settingsError: clearSettingsError
          ? null
          : settingsError ?? this.settingsError,
      error: clearError ? null : error ?? this.error,
      message: message,
      messageId: message == null ? messageId : messageId + 1,
      uploadingKeys: uploadingKeys ?? this.uploadingKeys,
    );
  }

  @override
  List<Object?> get props => [
    today,
    dateFrom,
    dateTo,
    anchor,
    load,
    statusFilter,
    selectedKeys,
    view,
    rows,
    employees,
    workdayStart,
    settings,
    settingsError,
    error,
    message,
    messageId,
    uploadingKeys,
  ];
}
