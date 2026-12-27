import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../inventory/domain/inventory_models.dart';
import '../../../inventory/domain/inventory_repository.dart';
import '../../../vacation/domain/entities/vacation_models.dart';
import '../../domain/hr_logic.dart';
import '../../domain/hr_models.dart';
import '../../domain/hr_repository.dart';

const _equipmentLimit = 100;

enum HrPart { files, requests, equipment, schedule, absences, basis }

class HrCardState extends Equatable {
  const HrCardState({
    this.loading = true,
    this.files = const [],
    this.requests = const [],
    this.equipment = const [],
    this.employee,
    this.absences = const [],
    this.basis = const [],
    this.errors = const {},
    this.busy = const {},
  });

  final bool loading;
  final List<PersonnelFile> files;
  final List<LeaveRequest> requests;
  final List<InventoryItem> equipment;
  final ScheduleEmployee? employee;
  final List<AbsenceDay> absences;
  final List<BasisDocument> basis;
  final Map<HrPart, String> errors;
  final Set<String> busy;

  int get documentCount =>
      dossierFiles(files).length + requests.length + basis.length;

  HrCardState copyWith({
    bool? loading,
    List<PersonnelFile>? files,
    Map<HrPart, String>? errors,
    Set<String>? busy,
  }) => HrCardState(
    loading: loading ?? this.loading,
    files: files ?? this.files,
    requests: requests,
    equipment: equipment,
    employee: employee,
    absences: absences,
    basis: basis,
    errors: errors ?? this.errors,
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => [
    loading,
    files,
    requests,
    equipment,
    employee,
    absences,
    basis,
    errors,
    busy,
  ];
}

class HrCardCubit extends Cubit<HrCardState> {
  HrCardCubit({
    required HrRepository repository,
    required InventoryRepository inventory,
    required this.userId,
    required this.year,
    required this.onPhoto,
  }) : _hr = repository,
       _inventory = inventory,
       super(const HrCardState());

  final HrRepository _hr;
  final InventoryRepository _inventory;
  final int userId;
  final int year;
  final void Function(String? version) onPhoto;
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    final before = state;
    final errors = <HrPart, String>{};
    emit(before.copyWith(loading: true));

    Future<T> part<T>(HrPart part, Future<T> Function() fetch, T old) async {
      try {
        return await fetch();
      } catch (e) {
        errors[part] = userErrorText(e);
        return old;
      }
    }

    Future<(ScheduleEmployee?, List<AbsenceDay>, List<BasisDocument>)>
    schedule() async {
      final employee = await part(
        HrPart.schedule,
        () => _hr.scheduleEmployee(userId, year),
        before.employee,
      );
      if (employee == null) {
        return (null, const <AbsenceDay>[], const <BasisDocument>[]);
      }
      final (absences, basis) = await (
        part(
          HrPart.absences,
          () => _hr.absences(employee.id, year),
          before.absences,
        ),
        part(
          HrPart.basis,
          () => _hr.basisDocuments(employee.id, year),
          before.basis,
        ),
      ).wait;
      return (employee, absences, basis);
    }

    final (files, requests, equipment, leave) = await (
      part(HrPart.files, () => _hr.files(userId), before.files),
      part(HrPart.requests, () => _hr.leaveRequests(userId), before.requests),
      part(HrPart.equipment, () async {
        final page = await _inventory.items(
          InventoryQuery(limit: _equipmentLimit, assignedTo: userId),
        );
        return page.items;
      }, before.equipment),
      schedule(),
    ).wait;
    if (isClosed || request != _request) return;
    emit(
      HrCardState(
        loading: false,
        files: files,
        requests: requests,
        equipment: equipment,
        employee: leave.$1,
        absences: leave.$2,
        basis: leave.$3,
        errors: errors,
        busy: state.busy,
      ),
    );
  }

  Future<String?> _act(String key, Future<void> Function() action) async {
    if (state.busy.contains(key)) return null;
    emit(state.copyWith(busy: {...state.busy, key}));
    String? error;
    try {
      await action();
    } catch (e) {
      error = userErrorText(e);
    }
    if (!isClosed) {
      emit(state.copyWith(busy: {...state.busy}..remove(key)));
    }
    return error;
  }

  Future<void> _refreshFiles() async {
    try {
      final files = await _hr.files(userId);
      if (isClosed) return;
      emit(
        state.copyWith(
          files: files,
          errors: {...state.errors}..remove(HrPart.files),
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          errors: {...state.errors, HrPart.files: userErrorText(e)},
        ),
      );
    }
  }

  Future<String?> upload(DossierSlot slot, List<HrUpload> files) =>
      _act(slot.id, () async {
        try {
          for (final file in files) {
            await _hr.upload(userId, slot, file);
          }
        } finally {
          await _refreshFiles();
        }
      });

  Future<String?> delete(PersonnelFile file) => _act(file.id, () async {
    await _hr.delete(file);
    if (!isClosed) {
      emit(
        state.copyWith(
          files: [
            for (final row in state.files)
              if (row.id != file.id) row,
          ],
        ),
      );
    }
    if (file.primary) onPhoto(null);
  });

  Future<String?> uploadPhoto(Uint8List jpeg) => _act('photo', () async {
    final photo = await _hr.uploadPhoto(userId, jpeg);
    onPhoto(photo.created.isEmpty ? photo.id : photo.created);
    await _refreshFiles();
  });
}
