import 'file_admin_models.dart';
import 'file_logic.dart';
import 'file_models.dart';

const int ruleNoteLimit = 500;
const accessPauseDays = [1, 7, 30];

const matterRuleLevels = [
  FileLevel.read,
  FileLevel.edit,
  FileLevel.manage,
  FileLevel.deny,
];

const folderRuleLevels = [
  ShareLevel.own,
  ShareLevel.read,
  ShareLevel.edit,
  ShareLevel.deny,
];

const fileRuleLevels = [ShareLevel.read, ShareLevel.edit, ShareLevel.deny];

String matterLevelHint(FileLevel level) => switch (level) {
  FileLevel.read => 'Открывает дело и свои файлы, без изменений',
  FileLevel.edit => 'Загружает и меняет свои файлы',
  FileLevel.manage => 'Управляет доступом к делу',
  FileLevel.deny => 'Этическая стена: полностью скрывает дело',
  FileLevel.none => '',
};

String fileLevelHint(ShareLevel level) => switch (level) {
  ShareLevel.read => 'Только этот файл, без изменений',
  ShareLevel.edit => 'Этот файл можно изменять',
  ShareLevel.deny => 'Файл скрыт, даже если папка открыта',
  _ => '',
};

DateTime endOfDay(DateTime day) =>
    DateTime(day.year, day.month, day.day, 23, 59, 59);

enum RuleStep { keep, put, drop }

RuleStep matterRuleStep({
  required AccessSource? source,
  required FileLevel level,
  required bool closed,
  required RuleTerms terms,
}) {
  final base = closed ? FileLevel.read : FileLevel.edit;
  if (level != base || !terms.isEmpty) return RuleStep.put;
  return switch (source) {
    AccessSource.both => RuleStep.drop,
    AccessSource.timeTracking => RuleStep.keep,
    _ => RuleStep.put,
  };
}

RuleStep folderRuleStep(
  FolderMember member,
  ShareLevel level,
  RuleTerms terms,
) {
  final inherited = member.inherited?.level;
  final opened = inherited?.opens ?? false;
  final own = member.rule != null;
  if (level == ShareLevel.own && !terms.limited) {
    if (opened) return RuleStep.put;
    return own ? RuleStep.drop : RuleStep.keep;
  }
  if (level == inherited && !terms.limited) {
    return own ? RuleStep.drop : RuleStep.keep;
  }
  return RuleStep.put;
}

bool isPartnerPosition(String position) =>
    RegExp('partner|партн[её]р', caseSensitive: false).hasMatch(position);

ShareLevel folderSelection(FolderMember member, DateTime now) {
  if (member.partner) return ShareLevel.partner;
  final rule = member.rule;
  if (rule != null && rule.terms.suspended(now)) return rule.level;
  return member.effective ?? ShareLevel.own;
}

bool folderLocked(FolderMember member) =>
    member.inherited?.level == ShareLevel.deny;

({ShareLevel level, bool fixed, bool ruled}) folderFileLevel(
  FolderMember member,
  ShareFile file,
) {
  if (member.partner) {
    return (level: ShareLevel.partner, fixed: true, ruled: false);
  }
  if (file.createdById == member.userId) {
    return (level: ShareLevel.owner, fixed: true, ruled: false);
  }
  final rule = member.fileRules[file.id];
  return (
    level: rule ?? member.files[file.id] ?? ShareLevel.none,
    fixed: false,
    ruled: rule != null,
  );
}

enum PeopleFilter {
  all('Все'),
  explicit('Явные'),
  inherited('Из учёта'),
  temporary('Временные'),
  wall('Стены');

  const PeopleFilter(this.label);

  final String label;

  bool accepts(SecurityMember member) => switch (this) {
    all => true,
    explicit => member.explicit,
    inherited => !member.explicit,
    temporary => member.terms.limited,
    wall => member.level == FileLevel.deny,
  };
}

int _rank(SecurityMember member) => member.level == FileLevel.deny
    ? 0
    : member.terms.limited
    ? 1
    : member.explicit
    ? 2
    : 3;

List<SecurityMember> securityPeople(
  List<SecurityMember> members, {
  PeopleFilter filter = PeopleFilter.all,
  String query = '',
}) =>
    [
      for (final member in members)
        if (filter.accepts(member) &&
            (query.trim().isEmpty ||
                fileMatches('${member.name} ${member.position}', query.trim())))
          member,
    ]..sort((a, b) {
      final order = _rank(a).compareTo(_rank(b));
      return order != 0 ? order : compareFileNames(a.name, b.name);
    });

enum RiskFilter {
  all('Все'),
  walls('Стены'),
  temporary('Временные'),
  special('Особый доступ'),
  pending('Запросы');

  const RiskFilter(this.label);

  final String label;

  bool accepts(MatterRisk risk) => switch (this) {
    all => true,
    walls => risk.walls > 0,
    temporary => risk.limited > 0,
    special => risk.special > 0,
    pending => risk.pending > 0,
  };
}

List<FilesMatter> managedMatters(FilesDirectory directory) => [
  for (final client in directory.clients)
    for (final matter in client.matters)
      if (matter.level.canManage) matter,
];

List<({String client, List<FilesMatter> matters})> riskMatters(
  FilesDirectory directory,
  Map<String, MatterRisk> risks, {
  RiskFilter filter = RiskFilter.all,
  bool closed = false,
  String query = '',
}) {
  final text = query.trim();
  final groups = <String, List<FilesMatter>>{};
  for (final matter in managedMatters(directory)) {
    if (matter.closed && !closed) continue;
    if (!filter.accepts(risks[matter.id] ?? const MatterRisk())) continue;
    if (text.isNotEmpty &&
        !fileMatches(
          '${matter.clientName} ${matter.code} ${matter.name}',
          text,
        )) {
      continue;
    }
    (groups[matter.clientName] ??= []).add(matter);
  }
  final names = groups.keys.toList()..sort(compareFileNames);
  return [
    for (final name in names)
      (
        client: name,
        matters: groups[name]!
          ..sort((a, b) => compareFileNames(a.name, b.name)),
      ),
  ];
}

String matrixKey(int userId, String id) => '$userId:$id';

ShareLevel folderCell(MatterMatrix matrix, MatrixPerson person, String id) {
  if (person.partner) return ShareLevel.partner;
  final cell = matrix.folderCells[matrixKey(person.id, id)];
  if (cell != null) return cell;
  return switch (person.level) {
    FileLevel.none || FileLevel.deny => ShareLevel.none,
    _ => ShareLevel.own,
  };
}

ShareLevel fileCell(MatterMatrix matrix, MatrixPerson person, ShareFile file) {
  if (person.partner) return ShareLevel.partner;
  final folderId = file.folderId;
  final folder = folderId == null
      ? null
      : matrix.folderCells[matrixKey(person.id, folderId)];
  if (folder == ShareLevel.deny) return ShareLevel.deny;
  if (file.createdById == person.id) return ShareLevel.edit;
  final rule = matrix.fileRules[matrixKey(person.id, file.id)]?.effective;
  if (rule != null) return rule;
  if (folder != null && folder.opens && !file.restricted) return folder;
  return ShareLevel.none;
}

typedef MatrixRow = ({int depth, MatrixFolder? folder, ShareFile? file});

List<MatrixPerson> matrixPeople(
  MatterMatrix matrix, {
  String query = '',
  bool onlyRules = false,
}) {
  final text = query.trim();
  final ruled = {
    for (final key in matrix.folderRules.keys.followedBy(matrix.fileRules.keys))
      key.substring(0, key.indexOf(':')),
  };
  return [
    for (final person in matrix.people)
      if ((text.isEmpty ||
              fileMatches('${person.name} ${person.position}', text)) &&
          (!onlyRules || ruled.contains('${person.id}')))
        person,
  ];
}

List<MatrixRow> matrixRows(
  MatterMatrix matrix, {
  String query = '',
  Set<String> opened = const {},
}) {
  final text = query.trim();
  final known = {for (final folder in matrix.folders) folder.id};
  String? parent(String? id) => known.contains(id) ? id : null;
  final folders = <String?, List<MatrixFolder>>{};
  final files = <String?, List<ShareFile>>{};
  for (final folder in matrix.folders) {
    (folders[parent(folder.parentId)] ??= []).add(folder);
  }
  for (final file in matrix.documents) {
    (files[parent(file.folderId)] ??= []).add(file);
  }
  for (final list in folders.values) {
    list.sort((a, b) => compareFileNames(a.name, b.name));
  }
  for (final list in files.values) {
    list.sort((a, b) => compareFileNames(a.name, b.name));
  }
  final seen = <String>{};
  List<MatrixRow> walk(String? id, int depth, {required bool all}) {
    final rows = <MatrixRow>[];
    for (final folder in folders[id] ?? const <MatrixFolder>[]) {
      if (!seen.add(folder.id)) continue;
      final named = text.isEmpty || fileMatches(folder.name, text);
      final inner = walk(folder.id, depth + 1, all: named);
      if (!named && inner.isEmpty) continue;
      rows.add((depth: depth, folder: folder, file: null));
      if (text.isNotEmpty || opened.contains(folder.id)) rows.addAll(inner);
    }
    for (final file in files[id] ?? const <ShareFile>[]) {
      if (all || fileMatches(file.name, text)) {
        rows.add((depth: depth, folder: null, file: file));
      }
    }
    return rows;
  }

  return walk(null, 0, all: text.isEmpty);
}
