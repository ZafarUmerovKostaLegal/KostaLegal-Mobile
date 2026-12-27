import 'package:equatable/equatable.dart';

import '../../admin/domain/admin_models.dart';
import '../../contacts/domain/contacts_models.dart';
import '../../vacation/domain/entities/vacation_models.dart';
import '../../vacation/domain/utils/vacation_logic.dart';
import 'hr_models.dart';

const _megabyte = 1024 * 1024;
const dossierSizeLimit = 25 * _megabyte;
const photoSourceLimit = 40 * _megabyte;
const dossierExtensions = [
  'pdf',
  'jpg',
  'jpeg',
  'png',
  'webp',
  'gif',
  'heic',
  'doc',
  'docx',
  'xls',
  'xlsx',
  'txt',
];
const photoExtensions = ['jpg', 'jpeg', 'png', 'webp', 'gif', 'heic'];

final _spaces = RegExp(r'\s+');

String _key(String value) =>
    value.trim().toLowerCase().replaceAll('ё', 'е').replaceAll(_spaces, ' ');

String _extension(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}

enum HrSort {
  name('По имени'),
  position('По должности'),
  newest('Сначала новые');

  const HrSort(this.label);

  final String label;
}

class HrFilter extends Equatable {
  const HrFilter({
    this.query = '',
    this.position = '',
    this.role = '',
    this.sort = HrSort.name,
  });

  final String query;
  final String position;
  final String role;
  final HrSort sort;

  int get count =>
      (position.isEmpty ? 0 : 1) +
      (role.isEmpty ? 0 : 1) +
      (sort == HrSort.name ? 0 : 1);

  HrFilter withQuery(String query) =>
      HrFilter(query: query, position: position, role: role, sort: sort);

  @override
  List<Object?> get props => [query, position, role, sort];
}

List<AdminUser> hrStaff(List<AdminUser> users) => [
  for (final user in users)
    if (user.active) user,
];

int _byName(AdminUser a, AdminUser b) => _key(a.title).compareTo(_key(b.title));

List<AdminUser> hrPeople(List<AdminUser> staff, HrFilter filter) {
  final query = _key(filter.query);
  final found = [
    for (final user in staff)
      if ((filter.position.isEmpty ||
              (user.position ?? '').trim() == filter.position) &&
          (filter.role.isEmpty || user.role.trim() == filter.role) &&
          (query.isEmpty ||
              [
                user.title,
                user.email,
                user.position ?? '',
                user.role,
              ].any((part) => _key(part).contains(query))))
        user,
  ];
  found.sort(switch (filter.sort) {
    HrSort.name => _byName,
    HrSort.position => (a, b) {
      final order = _key(a.position ?? '').compareTo(_key(b.position ?? ''));
      return order != 0 ? order : _byName(a, b);
    },
    HrSort.newest => (a, b) {
      final (first, second) = (a.createdAt, b.createdAt);
      if (first == null || second == null) {
        return first == second
            ? _byName(a, b)
            : first == null
            ? 1
            : -1;
      }
      final order = second.compareTo(first);
      return order != 0 ? order : _byName(a, b);
    },
  });
  return found;
}

List<String> _distinct(Iterable<String> values) {
  final found = {
    for (final value in values)
      if (value.trim().isNotEmpty) value.trim(),
  }.toList();
  return found..sort((a, b) => _key(a).compareTo(_key(b)));
}

List<String> hrPositions(List<AdminUser> staff) =>
    _distinct(staff.map((user) => user.position ?? ''));

List<String> hrRoles(List<AdminUser> staff) =>
    _distinct(staff.map((user) => user.role));

bool isPartnerAccess(String role) {
  final key = _key(role);
  return key.contains('партн') || key.contains('partner');
}

typedef HrStats = ({int total, int photos, int partners, int positions});

HrStats hrStats(List<AdminUser> staff, Map<int, String> photos) => (
  total: staff.length,
  photos: staff
      .where(
        (user) =>
            photos.containsKey(user.id) ||
            (user.picture ?? '').trim().isNotEmpty,
      )
      .length,
  partners: staff.where((user) => isPartnerAccess(user.role)).length,
  positions: hrPositions(staff).length,
);

String? hrExtension(AdminUser user, List<InternalExtension> rows) {
  final name = _key(user.title);
  if (name.isEmpty) return null;
  final named = [
    for (final row in rows)
      if (_key(row.fullName).isNotEmpty) (_key(row.fullName), row.extension),
  ];
  for (final (key, extension) in named) {
    if (key == name) return extension;
  }
  for (final (key, extension) in named) {
    if (key.contains(name) || name.contains(key)) return extension;
  }
  return null;
}

bool isPersonnelImage(PersonnelFile file) =>
    const {
      'jpg',
      'jpeg',
      'png',
      'webp',
      'gif',
    }.contains(_extension(file.name)) ||
    file.type.startsWith('image/');

String? dossierProblem(HrUpload file) {
  if (!dossierExtensions.contains(_extension(file.name))) {
    return '«${file.name}»: такой тип файла не принимается';
  }
  if (file.size <= 0) return 'Файл «${file.name}» пустой';
  if (file.size > dossierSizeLimit) return 'Файл «${file.name}» больше 25 МБ';
  return null;
}

String? photoProblem(HrUpload file) {
  if (!photoExtensions.contains(_extension(file.name))) {
    return 'Для фото нужен снимок JPG, PNG, WEBP, GIF или HEIC';
  }
  if (file.size <= 0) return 'Файл «${file.name}» пустой';
  if (file.size > photoSourceLimit) return 'Снимок больше 40 МБ';
  return null;
}

List<PersonnelFile> dossierFiles(List<PersonnelFile> files) => [
  for (final file in files)
    if (file.slot != 'photo') file,
];

List<AbsenceSpan> absenceSpans(List<AbsenceDay> days) {
  final sorted = [...days]
    ..sort((a, b) {
      final order = a.date.compareTo(b.date);
      return order != 0 ? order : a.kind.compareTo(b.kind);
    });
  final spans = <AbsenceSpan>[];
  for (final day in sorted) {
    final last = spans.lastOrNull;
    final next =
        last != null &&
        last.kind == day.kind &&
        last.kindCode == day.kindCode &&
        leaveDaysInclusive(last.to, day.date) == 2;
    if (next) spans.removeLast();
    spans.add(
      AbsenceSpan(
        from: next ? last.from : day.date,
        to: day.date,
        kind: day.kind,
        kindCode: day.kindCode,
        days: next ? last.days + 1 : 1,
      ),
    );
  }
  return spans;
}
