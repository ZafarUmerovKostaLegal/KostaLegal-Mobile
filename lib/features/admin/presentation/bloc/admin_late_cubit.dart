import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../attendance/domain/entities/attendance_row.dart';
import '../../../attendance/domain/entities/workday_settings.dart';
import '../../../attendance/domain/repositories/attendance_repository.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../../domain/admin_repository.dart';

class AdminLateState extends Equatable {
  const AdminLateState({this.report, this.loading = true, this.error});

  final LateReport? report;
  final bool loading;
  final String? error;

  @override
  List<Object?> get props => [report, loading, error];
}

class AdminLateCubit extends Cubit<AdminLateState> {
  AdminLateCubit({
    required AttendanceRepository attendance,
    required AdminRepository repository,
    DateTime Function() now = DateTime.now,
  }) : _attendance = attendance,
       _repository = repository,
       _now = now,
       super(const AdminLateState());

  final AttendanceRepository _attendance;
  final AdminRepository _repository;
  final DateTime Function() _now;
  int _request = 0;

  Future<List<AttendanceRow>> _daily(String day) async {
    try {
      return (await _attendance.fetchDailyReport(day)).rows;
    } catch (_) {
      return const [];
    }
  }

  Future<WorkdaySettings> _workday() async {
    try {
      return await _attendance.fetchWorkdaySettings();
    } catch (_) {
      return WorkdaySettings.defaults;
    }
  }

  Future<void> load() async {
    final request = ++_request;
    emit(AdminLateState(report: state.report));
    final day = toIsoDay(_now());
    final daily = _daily(day);
    final workday = _workday();
    try {
      final records = await _attendance.fetchRangeRecords(
        dateFrom: day,
        dateTo: day,
      );
      final report = buildLateReport(
        records: records,
        daily: await daily,
        workday: await workday,
      );
      if (isClosed || request != _request) return;
      emit(AdminLateState(report: report, loading: false));
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(
        AdminLateState(
          report: state.report,
          loading: false,
          error: userErrorText(e),
        ),
      );
    }
  }

  Future<Uint8List> photo(String url) => _repository.photo(url);
}
