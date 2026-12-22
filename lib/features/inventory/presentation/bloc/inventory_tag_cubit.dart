import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/equipment_qr.dart';
import '../../domain/inventory_logic.dart';
import '../../domain/inventory_models.dart';
import '../../domain/inventory_repository.dart';

class InventoryTagState extends Equatable {
  const InventoryTagState({
    required this.code,
    this.canAdd = false,
    this.loading = false,
    this.saving = false,
    this.item,
    this.error,
    this.formError,
    this.categories = const [],
    this.statuses = inventoryStatusFallback,
  });

  final String? code;
  final bool canAdd;
  final bool loading;
  final bool saving;
  final InventoryItem? item;
  final String? error;
  final String? formError;
  final List<InventoryCategory> categories;
  final List<InventoryStatus> statuses;

  String get categoryName =>
      categories.where((c) => c.id == item?.categoryId).firstOrNull?.name ??
      '—';

  String get statusLabel =>
      statuses.where((s) => s.value == item?.status).firstOrNull?.label ??
      item?.status ??
      '—';

  InventoryTagState copyWith({
    bool? loading,
    bool? saving,
    InventoryItem? item,
    String? Function()? error,
    String? Function()? formError,
    List<InventoryCategory>? categories,
    List<InventoryStatus>? statuses,
  }) => InventoryTagState(
    code: code,
    canAdd: canAdd,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    item: item ?? this.item,
    error: error == null ? this.error : error(),
    formError: formError == null ? this.formError : formError(),
    categories: categories ?? this.categories,
    statuses: statuses ?? this.statuses,
  );

  @override
  List<Object?> get props => [
    code,
    canAdd,
    loading,
    saving,
    item,
    error,
    formError,
    categories,
    statuses,
  ];
}

class InventoryTagCubit extends Cubit<InventoryTagState> {
  InventoryTagCubit({
    required InventoryRepository repository,
    required String rawCode,
    String? role,
  }) : _repository = repository,
       super(
         InventoryTagState(
           code: parseEquipmentQrCode(rawCode),
           canAdd: InventoryAccess.forRole(role).canEdit,
           loading: parseEquipmentQrCode(rawCode) != null,
         ),
       );

  final InventoryRepository _repository;

  void _emit(InventoryTagState next) {
    if (!isClosed) emit(next);
  }

  Future<void> load() async {
    final code = state.code;
    if (code == null) return;
    _emit(state.copyWith(loading: true, error: () => null));
    try {
      final (item, categories, statuses) = await (
        _repository.itemByNumber(code),
        _repository.categories().catchError((_) => const <InventoryCategory>[]),
        _repository.statuses().catchError((_) => inventoryStatusFallback),
      ).wait;
      _emit(
        state.copyWith(
          loading: false,
          item: item,
          categories: sortInventoryCategories(categories),
          statuses: statuses.isEmpty ? null : statuses,
        ),
      );
    } on ParallelWaitError<
      Object?,
      (AsyncError?, AsyncError?, AsyncError?)
    > catch (e) {
      final cause = e.errors.$1?.error ?? e;
      _emit(state.copyWith(loading: false, error: () => userErrorText(cause)));
    }
  }

  Future<void> create({
    required String name,
    required int? categoryId,
    required String serialNumber,
    required String status,
  }) async {
    final code = state.code;
    if (code == null || state.saving) return;
    final problem = inventoryDraftError(
      name: name,
      categoryId: categoryId,
      inventoryNumber: code,
    );
    if (problem != null) {
      _emit(state.copyWith(formError: () => problem));
      return;
    }
    _emit(state.copyWith(saving: true, formError: () => null));
    try {
      final item = await _repository.createItem(
        InventoryItemDraft(
          name: name,
          categoryId: categoryId!,
          inventoryNumber: code,
          serialNumber: serialNumber,
          status: status,
        ),
      );
      _emit(state.copyWith(saving: false, item: item));
    } catch (e) {
      _emit(state.copyWith(saving: false, formError: () => userErrorText(e)));
    }
  }
}
