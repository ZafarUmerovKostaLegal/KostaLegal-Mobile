import '../entities/vacation_schedule_models.dart';

const manualUserIdFloor = 2000000000;

const noTeamId = 'none';
const noTeamName = 'Без команды';

int compareNames(String a, String b) {
  final byText = a.toLowerCase().compareTo(b.toLowerCase());
  return byText != 0 ? byText : a.compareTo(b);
}

bool matchesStaffQuery(String query, Iterable<String?> values) {
  String plain(String value) => value.toLowerCase().replaceAll('ё', 'е');
  final text = plain(values.whereType<String>().join(' '));
  return plain(query).trim().split(RegExp(r'\s+')).every(text.contains);
}

bool isServiceAccount(String? email, String? name) {
  final login = (email ?? '').trim().toLowerCase().split('@').first;
  final title = (name ?? '')
      .trim()
      .toLowerCase()
      .replaceAll('ё', 'е')
      .replaceAll(RegExp(r'\s+'), ' ');
  return const {'admin', 'info'}.contains(login) ||
      title == 'главный администратор';
}

List<StaffOption> sortStaff(Iterable<StaffOption> staff) =>
    staff.toList()..sort((a, b) => compareNames(a.name, b.name));

List<StaffOption> mergeStaff(
  Iterable<StaffOption> tracked,
  Iterable<SchedulePerson> people,
) {
  final byId = <int, StaffOption>{};
  for (final option in tracked) {
    byId.putIfAbsent(option.userId, () => option);
  }
  for (final person in people) {
    final userId = person.authUserId;
    if (userId != null && userId >= manualUserIdFloor) {
      byId.putIfAbsent(
        userId,
        () => StaffOption(userId: userId, name: person.name),
      );
    }
  }
  return sortStaff(byId.values);
}

List<VacationTeam> sortTeams(Iterable<VacationTeam> teams) =>
    teams.toList()..sort((a, b) => compareNames(a.name, b.name));

class StaffGroup {
  const StaffGroup(this.id, this.name, this.people);

  final String id;
  final String name;
  final List<SchedulePerson> people;
}

List<StaffGroup> groupStaff(
  Iterable<SchedulePerson> people,
  Iterable<VacationTeam> teams, {
  String query = '',
}) {
  final shown = [
    for (final person in people)
      if (matchesStaffQuery(query, [person.name, person.email])) person,
  ]..sort((a, b) => compareNames(a.name, b.name));
  final placed = <int>{};
  final groups = <StaffGroup>[];
  for (final team in sortTeams(teams)) {
    final members = [
      for (final person in shown)
        if (team.memberIds.contains(person.authUserId)) person,
    ];
    if (members.isEmpty) continue;
    placed.addAll(members.map((person) => person.id));
    groups.add(StaffGroup(team.id, team.name, members));
  }
  final rest = [
    for (final person in shown)
      if (!placed.contains(person.id)) person,
  ];
  if (rest.isNotEmpty) groups.add(StaffGroup(noTeamId, noTeamName, rest));
  return groups;
}

String leaveDocumentFileName(LeaveDocument document) {
  final span = document.from == document.to
      ? document.from
      : '${document.from}—${document.to}';
  return 'Заявление $span${document.signed ? ' (подписано)' : ''}.pdf';
}

bool isPdfName(String name) => name.toLowerCase().endsWith('.pdf');
