import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../contacts/domain/contacts_models.dart';
import '../../../contacts/domain/contacts_repository.dart';
import '../../domain/hr_logic.dart';
import '../../domain/hr_repository.dart';

class HrPeopleState extends Equatable {
  const HrPeopleState({
    this.staff = const [],
    this.photos = const {},
    this.extensions,
    this.filter = const HrFilter(),
    this.loading = true,
    this.loaded = false,
    this.error,
  });

  final List<AdminUser> staff;
  final Map<int, String> photos;
  final List<InternalExtension>? extensions;
  final HrFilter filter;
  final bool loading;
  final bool loaded;
  final String? error;

  List<AdminUser> get visible => hrPeople(staff, filter);

  HrPeopleState _with({
    List<AdminUser>? staff,
    Map<int, String>? photos,
    List<InternalExtension>? extensions,
    HrFilter? filter,
    bool? loading,
    bool? loaded,
    String? error,
  }) => HrPeopleState(
    staff: staff ?? this.staff,
    photos: photos ?? this.photos,
    extensions: extensions ?? this.extensions,
    filter: filter ?? this.filter,
    loading: loading ?? this.loading,
    loaded: loaded ?? this.loaded,
    error: error,
  );

  @override
  List<Object?> get props => [
    staff,
    photos,
    extensions,
    filter,
    loading,
    loaded,
    error,
  ];
}

Future<T?> _orNull<T>(Future<T> request) async {
  try {
    return await request;
  } catch (_) {
    return null;
  }
}

class HrPeopleCubit extends Cubit<HrPeopleState> {
  HrPeopleCubit({
    required HrRepository repository,
    required ContactsRepository contacts,
  }) : _hr = repository,
       _contacts = contacts,
       super(const HrPeopleState());

  final HrRepository _hr;
  final ContactsRepository _contacts;
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    emit(state._with(loading: true));
    final photos = _orNull(_hr.photoVersions());
    final extensions = _orNull(_contacts.extensions());
    try {
      final users = await _hr.people();
      final versions = await photos;
      final rows = await extensions;
      if (isClosed || request != _request) return;
      emit(
        state._with(
          staff: hrStaff(users),
          photos: versions,
          extensions: rows,
          loading: false,
          loaded: true,
        ),
      );
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(state._with(loading: false, error: userErrorText(e)));
    }
  }

  void search(String query) =>
      emit(state._with(filter: state.filter.withQuery(query)));

  void apply(HrFilter filter) => emit(state._with(filter: filter));

  void setPhoto(int userId, String? version) {
    if (isClosed) return;
    emit(
      state._with(
        photos: {
          for (final MapEntry(:key, :value) in state.photos.entries)
            if (key != userId) key: value,
          userId: ?version,
        },
      ),
    );
  }
}
