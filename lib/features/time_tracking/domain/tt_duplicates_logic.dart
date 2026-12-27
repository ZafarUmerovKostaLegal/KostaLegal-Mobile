import 'entities/tt_duplicates.dart';

List<DuplicateGroup> splitDuplicatesByDay(List<DuplicateGroup> groups) {
  final result = <DuplicateGroup>[];
  for (final group in groups) {
    final days = <String, List<DuplicateEntry>>{};
    for (final entry in group.entries) {
      final day = entry.workDate.isEmpty ? group.workDate : entry.workDate;
      (days[day] ??= []).add(entry);
    }
    for (final day in days.keys.toList()..sort()) {
      final entries = days[day]!;
      if (entries.length < 2) continue;
      result.add(
        DuplicateGroup(
          id: days.length == 1 ? group.id : '${group.id}__$day',
          workDate: day,
          userId: group.userId,
          userName: group.userName,
          taskName: group.taskName,
          entries: [...entries]..sort(_byCreation),
        ),
      );
    }
  }
  return result;
}

int _byCreation(DuplicateEntry a, DuplicateEntry b) {
  if (a.createdAt.isEmpty != b.createdAt.isEmpty) {
    return a.createdAt.isEmpty ? 1 : -1;
  }
  final first = DateTime.tryParse(a.createdAt);
  final second = DateTime.tryParse(b.createdAt);
  final order = first != null && second != null
      ? first.compareTo(second)
      : a.createdAt.compareTo(b.createdAt);
  return order != 0 ? order : a.id.compareTo(b.id);
}

Set<String> repeatedKeys(List<DuplicateGroup> groups) => {
  for (final group in groups)
    for (final entry in group.entries.skip(1)) entry.key,
};

bool canArchiveMore(
  DuplicateGroup group,
  Set<String> picked,
  DuplicateEntry entry,
) =>
    picked.contains(entry.key) ||
    group.entries.any((e) => e.key != entry.key && !picked.contains(e.key));
