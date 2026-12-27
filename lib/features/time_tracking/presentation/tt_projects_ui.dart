import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_search_sheet.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../admin/domain/admin_logic.dart';
import '../../admin/presentation/admin_ui.dart';
import '../domain/entities/tt_projects.dart';

Color projectStateColor(ProjectState state) => switch (state) {
  ProjectState.active => adminSuccess,
  ProjectState.paused => adminWarning,
  ProjectState.archived => adminNeutral,
};

class ProjectStateTag extends StatelessWidget {
  const ProjectStateTag(this.state, {super.key});

  final ProjectState state;

  @override
  Widget build(BuildContext context) =>
      AppTag(label: state.label, color: projectStateColor(state), dot: true);
}

class UsageBar extends StatelessWidget {
  const UsageBar(this.percent, {super.key});

  final double percent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: LinearProgressIndicator(
        value: (percent / 100).clamp(0, 1).toDouble(),
        minHeight: 6,
        backgroundColor: scheme.surfaceContainerHighest,
        color: percent > 100
            ? adminDanger
            : percent >= ProjectForm.defaultAlertPercent
            ? adminWarning
            : scheme.primary,
      ),
    );
  }
}

String amountOrHours(double value, String? currency) =>
    currency == null ? '${formatHours(value)} ч' : formatMoney(value, currency);

class InfoLine extends StatelessWidget {
  const InfoLine(this.icon, this.text, {super.key, this.onTap});

  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: onTap == null ? 4 : 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppIcon(icon, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: adminNoteStyle(context).copyWith(
                  fontSize: 13.5,
                  color: onTap == null ? scheme.onSurface : scheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ValueRow extends StatelessWidget {
  const ValueRow(this.label, this.value, {super.key, this.note});

  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: adminNoteStyle(context).copyWith(
                  fontSize: 13.5,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              if (note case final note?)
                Text(note, style: adminNoteStyle(context)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: adminTitleStyle(context).copyWith(fontSize: 14),
          ),
        ),
      ],
    ),
  );
}

Future<ClientInfo?> pickClient(
  BuildContext context,
  List<ClientInfo> clients, {
  String? selected,
}) => showAppSearchSheet<ClientInfo>(
  context: context,
  title: 'Клиент',
  icon: Icons.business_outlined,
  searchHint: 'Название клиента',
  emptyText: 'Клиенты не найдены',
  search: (query) {
    final text = query.trim().toLowerCase();
    return [
      for (final client in clients)
        if (client.name.toLowerCase().contains(text)) client,
    ];
  },
  itemBuilder: (_, client, onTap) => AppSheetAction(
    icon: Icons.business_outlined,
    label: client.name,
    selected: client.id == selected,
    trailing: client.id == selected ? null : const SizedBox.shrink(),
    onTap: onTap,
  ),
);

Future<void> openProject(BuildContext context, ProjectInfo project) =>
    context.push<void>(
      AppRoutes.projectDetailPath(project.id, clientId: project.clientId),
    );

Future<void> openNewProject(BuildContext context, {String? clientId}) async {
  final created = await context.push<ProjectInfo>(
    AppRoutes.newProjectPath(clientId: clientId),
  );
  if (created != null && context.mounted) await openProject(context, created);
}
