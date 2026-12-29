import 'package:flutter/material.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../../file_manager/presentation/files_ui.dart';
import '../../domain/security_logic.dart';
import '../../domain/security_models.dart';
import '../security_ui.dart';

Future<void> openGuardEvent(
  BuildContext context,
  SecurityEnv env,
  GuardEvent event,
  List<GuardEvent> journal,
) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute(
    builder: (_) => GuardEventPage(
      env: env,
      event: event,
      history: guardHistory(journal, event),
    ),
  ),
);

class GuardEventPage extends StatelessWidget {
  const GuardEventPage({
    super.key,
    required this.env,
    required this.event,
    required this.history,
  });

  final SecurityEnv env;
  final GuardEvent event;
  final GuardHistory history;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = history.summary;
    final color = context.readableInk(event.status.color);
    return Scaffold(
      appBar: AppBar(
        title: Text(event.kind == GuardKind.clip ? 'Буфер обмена' : 'Файл'),
      ),
      body: SafeArea(
        top: false,
        child: ResponsivePageBody(
          edgeToEdge: true,
          child: Builder(
            builder: (context) => ListView(
              padding: PageInsets.list(context, top: 12),
              children: [
                SelectableText(
                  event.name,
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                AppHint(
                  event.folder.isEmpty ? 'Не сохранялся на диск' : event.folder,
                ),
                const SizedBox(height: 4),
                AppHint(userLine(event.user)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: event.status.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppIcon(event.kind.icon, size: 20, color: color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              eventTitle(event),
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: color,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              joinFacts([
                                momentLabel(event.at),
                                event.channel.label,
                                event.process,
                                if (event.target.isNotEmpty)
                                  'куда: ${event.target}',
                              ]),
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                color: scheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (event.hasFile)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => openGuardFile(
                          context,
                          env,
                          id: event.id,
                          name: event.name,
                          size: event.size,
                        ),
                        icon: const AppIcon(
                          Icons.visibility_outlined,
                          size: 18,
                        ),
                        label: const Text('Просмотр'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => saveGuardFile(
                          context,
                          env,
                          id: event.id,
                          name: event.name,
                        ),
                        icon: const AppIcon(Icons.download_rounded, size: 18),
                        label: const Text('Скачать'),
                      ),
                    ],
                  )
                else
                  const AppHint('Копия файла для этого события не сохранена'),
                if (event.kind != GuardKind.clip) ...[
                  const SizedBox(height: 18),
                  AdminStats([
                    AdminStat(
                      '${summary.blocked}',
                      'Блокировок',
                      summary.blocked > 0 ? guardDanger : null,
                    ),
                    AdminStat('${summary.copies}', 'Копий'),
                    AdminStat('${summary.edits}', 'Изменений'),
                  ]),
                ],
                if (history.targets.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  RankList(
                    title: 'Куда пытались отправить',
                    rows: history.targets,
                    color: guardDanger,
                  ),
                ],
                const SizedBox(height: 18),
                AppSectionTitle('История · ${history.events.length}'),
                for (final row in history.events)
                  _HistoryRow(
                    row: row,
                    selected: row.id == event.id,
                    onOpen: row.hasFile
                        ? () => openGuardFile(
                            context,
                            env,
                            id: row.id,
                            name: row.name,
                            size: row.size,
                          )
                        : null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.row, required this.selected, this.onOpen});

  final GuardEvent row;
  final bool selected;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => FileRow(
    leading: EventBadge(event: row),
    title: eventTitle(row),
    subtitle: joinFacts([
      momentLabel(row.at),
      eventDetail(row),
      if (row.process != eventDetail(row)) row.process,
    ]),
    subtitleLines: 3,
    selected: selected,
    trailing: onOpen == null
        ? null
        : IconButton(
            tooltip: 'Открыть сохранённую копию',
            onPressed: onOpen,
            icon: const AppIcon(Icons.visibility_outlined, size: 20),
          ),
  );
}

class EventBadge extends StatelessWidget {
  const EventBadge({super.key, required this.event});

  final GuardEvent event;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: event.status.color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Center(
      child: AppIcon(
        event.kind.icon,
        size: 19,
        color: context.readableInk(event.status.color),
      ),
    ),
  );
}
