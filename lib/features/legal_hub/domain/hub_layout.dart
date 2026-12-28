import 'package:equatable/equatable.dart';

import 'hub_logic.dart';
import 'hub_models.dart';

const hubFolderNameLimit = 120;
const hubFoldersLimit = 40;
const hubColumnNameLimit = 80;
const hubCustomColumnsLimit = 40;

final _savable = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$');

enum HubFolderColor {
  slate('Серый'),
  ink('Тёмный'),
  accent('Синий'),
  warning('Янтарный'),
  success('Зелёный'),
  error('Красный');

  const HubFolderColor(this.label);

  final String label;
}

class HubFolder extends Equatable {
  const HubFolder({
    required this.id,
    required this.name,
    this.color = HubFolderColor.slate,
    this.projectIds = const [],
    this.collapsed = false,
  });

  final String id;
  final String name;
  final HubFolderColor color;
  final List<String> projectIds;
  final bool collapsed;

  HubFolder copyWith({
    String? name,
    HubFolderColor? color,
    List<String>? projectIds,
    bool? collapsed,
  }) => HubFolder(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
    projectIds: projectIds ?? this.projectIds,
    collapsed: collapsed ?? this.collapsed,
  );

  @override
  List<Object?> get props => [id, name, color, projectIds, collapsed];
}

class HubLayout extends Equatable {
  const HubLayout({this.folders = const [], this.archived = const {}});

  final List<HubFolder> folders;
  final Set<String> archived;

  HubFolder? folderOf(String projectId) => folders
      .where((folder) => folder.projectIds.contains(projectId))
      .firstOrNull;

  HubLayout add(HubFolder folder) =>
      HubLayout(folders: [...folders, folder], archived: archived);

  HubLayout replace(HubFolder folder) => HubLayout(
    folders: [for (final row in folders) row.id == folder.id ? folder : row],
    archived: archived,
  );

  HubLayout remove(String folderId) => HubLayout(
    folders: [
      for (final row in folders)
        if (row.id != folderId) row,
    ],
    archived: archived,
  );

  HubLayout move(String projectId, String? folderId) => HubLayout(
    folders: [
      for (final row in folders)
        row.copyWith(
          projectIds: [
            for (final id in row.projectIds)
              if (id != projectId) id,
            if (row.id == folderId) projectId,
          ],
        ),
    ],
    archived: archived,
  );

  HubLayout archive(String projectId, bool value) => HubLayout(
    folders: folders,
    archived: value
        ? {...archived, projectId}
        : {
            for (final id in archived)
              if (id != projectId) id,
          },
  );

  @override
  List<Object?> get props => [folders, archived];
}

typedef HubBoard = ({List<HubColumn> columns, HubLayout layout});

typedef HubProjectGroups = ({
  List<({HubFolder folder, List<HubProject> projects})> folders,
  List<HubProject> loose,
  List<HubProject> archived,
});

bool canArrangeHubProject(HubProject project) => _savable.hasMatch(project.id);

bool isHubCustomColumn(HubColumn column) =>
    !hubColumns.any((builtin) => builtin.id == column.id);

String hubNewId(String prefix, DateTime now) =>
    '$prefix-${now.microsecondsSinceEpoch.toRadixString(36)}';

HubProjectGroups groupHubProjects(
  List<HubProject> projects,
  HubLayout layout, {
  bool searching = false,
}) {
  final byId = {
    for (final project in projects)
      if (!layout.archived.contains(project.id)) project.id: project,
  };
  final folders = [
    for (final folder in layout.folders)
      (
        folder: folder,
        projects: [for (final id in folder.projectIds) ?byId.remove(id)],
      ),
  ];
  return (
    folders: [
      for (final group in folders)
        if (!searching || group.projects.isNotEmpty) group,
    ],
    loose: byId.values.toList(),
    archived: [
      for (final project in projects)
        if (layout.archived.contains(project.id)) project,
    ],
  );
}
