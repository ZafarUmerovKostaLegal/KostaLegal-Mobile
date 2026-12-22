import 'package:flutter/material.dart';

import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';

const _common = AdminProject(id: '', name: 'Во всех проектах');

Future<String?> pickProject(
  BuildContext context, {
  required String title,
  required List<AdminProject> projects,
  bool withCommon = false,
  String? selectedId,
}) async {
  final picked = await showAppSearchSheet<AdminProject>(
    context: context,
    title: title,
    icon: Icons.folder_outlined,
    searchHint: 'Проект или клиент',
    emptyText: 'Проекты не найдены',
    search: (query) => [
      if (withCommon && query.trim().isEmpty) _common,
      ...searchProjects(projects, query),
    ],
    itemBuilder: (_, project, onTap) {
      final common = project.id.isEmpty;
      final selected = project.id == (selectedId ?? (withCommon ? '' : null));
      return AppSheetAction(
        icon: common
            ? Icons.all_inclusive_rounded
            : project.active
            ? Icons.folder_outlined
            : Icons.archive_outlined,
        label: project.name,
        hint: common
            ? null
            : [
                if (project.client.isNotEmpty) project.client,
                if (!project.active) 'архивный',
              ].join(' · '),
        selected: selected,
        trailing: selected ? null : const SizedBox.shrink(),
        onTap: onTap,
      );
    },
  );
  return picked?.id;
}
