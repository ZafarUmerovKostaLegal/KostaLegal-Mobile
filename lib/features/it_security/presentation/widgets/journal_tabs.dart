import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../../file_manager/domain/file_logic.dart';
import '../../../file_manager/presentation/files_ui.dart';
import '../../domain/security_logic.dart';
import '../../domain/security_models.dart';
import '../bloc/security_cubit.dart';
import '../pages/guard_event_page.dart';
import '../security_ui.dart';

class _JournalList extends StatelessWidget {
  const _JournalList({
    required this.state,
    required this.count,
    required this.builder,
    this.scope,
    this.statuses = true,
  });

  final SecurityState state;
  final int count;
  final Widget Function(BuildContext context, int index) builder;
  final List<GuardEvent>? scope;
  final bool statuses;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SecurityCubit>();
    final filter = state.filter;
    final loaded = state.events.data != null;
    final stats = guardStats(scope ?? const []);
    final counts = statuses ? statusCounts(state.journal, filter) : null;
    return FilesList(
      loading: state.events.loading,
      error: state.events.error,
      onRefresh: cubit.load,
      count: count,
      builder: builder,
      header: [
        if (loaded && scope != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            child: AdminStats([
              AdminStat('${stats.events}', 'Событий'),
              AdminStat(
                '${stats.blocked}',
                'Блокировок',
                stats.blocked > 0 ? guardDanger : null,
              ),
              AdminStat('${stats.actions}', 'Действий'),
              AdminStat('${stats.files}', 'Файлов'),
            ]),
          ),
        if (loaded && counts != null)
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final status in [null, ...GuardStatus.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(
                        '${status?.filterLabel ?? 'Все'} · ${counts[status]}',
                      ),
                      selected: filter.status == status,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => cubit.apply(filter.withStatus(status)),
                    ),
                  ),
              ],
            ),
          ),
        if (state.journal.length >= eventFeedLimit)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: AppHint('Показаны последние $eventFeedLimit событий'),
          ),
      ],
      empty: AppEmptyState(
        icon: Icons.shield_outlined,
        title: state.journal.isEmpty
            ? 'Событий пока нет'
            : 'По этим фильтрам ничего нет',
        text: state.journal.isEmpty
            ? 'Здесь появятся действия с файлами на рабочих компьютерах'
            : 'Измените поиск или фильтр',
      ),
    );
  }
}

class EventsTab extends StatefulWidget {
  const EventsTab({super.key, required this.env, required this.state});

  final SecurityEnv env;
  final SecurityState state;

  @override
  State<EventsTab> createState() => _EventsTabState();
}

class _EventsTabState extends State<EventsTab> {
  final _open = <DateTime?, bool>{};

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final list = guardEvents(state.journal, state.filter);
    final user = state.user;
    final rows = <Object>[?user];
    for (final (index, day) in guardDays(list).indexed) {
      rows.add(day);
      if (_open[day.day] ?? index == 0) rows.addAll(day.events);
    }
    return _JournalList(
      state: state,
      scope: list,
      count: list.isEmpty ? 0 : rows.length,
      builder: (context, index) => switch (rows[index]) {
        final GuardUser user => _ReportCard(env: widget.env, user: user),
        final GuardDay day => _dayHeader(
          day,
          first: rows.first is GuardUser ? index == 1 : index == 0,
        ),
        final row => EventRow(
          event: row as GuardEvent,
          showUser: user == null,
          onTap: () => openGuardEvent(context, widget.env, row, state.journal),
        ),
      },
    );
  }

  Widget _dayHeader(GuardDay day, {required bool first}) {
    final open = _open[day.day] ?? first;
    return GroupHeader(
      key: ValueKey(day.day),
      title: dayLabel(day.day, widget.env.now()),
      summary: 'Событий: ${day.events.length} · Заблокировано: ${day.blocked}',
      open: open,
      onTap: () => setState(() => _open[day.day] = !open),
    );
  }
}

class EventRow extends StatelessWidget {
  const EventRow({
    super.key,
    required this.event,
    required this.showUser,
    required this.onTap,
  });

  final GuardEvent event;
  final bool showUser;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FileRow(
    leading: EventBadge(event: event),
    title: event.name,
    subtitle: joinFacts([
      timeLabel(event.at),
      if (showUser) event.user.login,
      event.kind.label,
      if (event.target.isNotEmpty) 'куда: ${event.target}',
    ]),
    tags: [
      AppTag(label: event.status.label, color: event.status.color),
      if (event.hasFile) const AppTag(label: 'Есть копия', color: adminNeutral),
    ],
    onTap: onTap,
  );
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.env, required this.user});

  final SecurityEnv env;
  final GuardUser user;

  Future<void> _open(BuildContext context) {
    final state = context.read<SecurityCubit>().state;
    final report = guardUserReport(state.journal, user, state.filter);
    return showAppSheet<void>(
      context: context,
      builder: (sheet) => AppSheetLayout(
        header: AppSheetHeader(
          icon: Icons.insert_chart_outlined_rounded,
          title: user.login,
          subtitle: user.host,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RankList(
              title: 'Блокировки по дням',
              rows: report.days,
              color: guardDanger,
            ),
            const SizedBox(height: 12),
            RankList(
              title: 'Куда чаще всего пытался отправить',
              rows: report.targets,
              color: guardDanger,
            ),
            const SizedBox(height: 12),
            RankList(
              title: 'Чаще всего в блокировках',
              rows: report.files,
              color: guardDanger,
            ),
          ],
        ),
        footer: AppSheetFooterButtons(
          secondaryLabel: 'Закрыть',
          onSecondary: () => Navigator.pop(sheet),
          primaryLabel: 'Скачать PDF',
          onPrimary: () {
            Navigator.pop(sheet);
            saveSecurityReport(context, env);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 8),
    child: AdminCard(
      onTap: () => _open(context),
      child: Row(
        children: [
          const AppIcon(Icons.insert_chart_outlined_rounded, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Отчёт: ${user.login}', style: adminTitleStyle(context)),
                const SizedBox(height: 2),
                Text(
                  'Блокировки по дням, получатели и файлы',
                  style: adminNoteStyle(context),
                ),
              ],
            ),
          ),
          const AppIcon(Icons.chevron_right_rounded, size: 20),
        ],
      ),
    ),
  );
}

class FilesTab extends StatelessWidget {
  const FilesTab({super.key, required this.env, required this.state});

  final SecurityEnv env;
  final SecurityState state;

  @override
  Widget build(BuildContext context) {
    final list = guardEvents(state.journal, state.filter);
    final files = guardFiles(list);
    return _JournalList(
      state: state,
      scope: list,
      count: files.length,
      builder: (context, index) {
        final file = files[index];
        final last = file.last;
        return FileRow(
          leading: FileBadge(kind: fileKindOf(last.name)),
          title: last.name,
          subtitle: joinFacts([
            if (state.user == null) last.user.login,
            last.kind.label,
            shortMoment(last.at),
          ]),
          tags: [
            if (file.blocked > 0)
              AppTag(label: 'Блокировок: ${file.blocked}', color: guardDanger),
            if (file.copies > 0)
              AppTag(label: 'Копий: ${file.copies}', color: guardInfo),
            if (file.edits > 0)
              AppTag(label: 'Изменений: ${file.edits}', color: guardInfo),
            AppTag(label: 'Всего: ${file.total}', color: adminNeutral),
          ],
          onTap: () => openGuardEvent(context, env, last, state.journal),
        );
      },
    );
  }
}

class PeopleTab extends StatelessWidget {
  const PeopleTab({super.key, required this.state, required this.onPick});

  final SecurityState state;
  final ValueChanged<GuardUser> onPick;

  @override
  Widget build(BuildContext context) {
    final people = guardPeople(state.journal, state.filter);
    final limits = state.limits.data;
    return _JournalList(
      state: state,
      statuses: false,
      count: people.length,
      builder: (context, index) {
        final person = people[index];
        final own = limits == null ? null : userLimit(limits, person.user);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AdminCard(
            onTap: () => onPick(person.user),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const AppIcon(Icons.computer_rounded, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            person.user.login,
                            style: adminTitleStyle(context),
                          ),
                          Text(
                            joinFacts([
                              person.user.host,
                              if (own != null) 'лимит $own МБ',
                            ]),
                            style: adminNoteStyle(context),
                          ),
                        ],
                      ),
                    ),
                    const AppIcon(Icons.chevron_right_rounded, size: 20),
                  ],
                ),
                const SizedBox(height: 12),
                AdminStats([
                  AdminStat('${person.events}', 'Событий'),
                  AdminStat(
                    '${person.blocked}',
                    'Блокировок',
                    person.blocked > 0 ? guardDanger : null,
                  ),
                  AdminStat('${person.files}', 'Файлов'),
                ]),
                const SizedBox(height: 8),
                AppHint(
                  person.last == null
                      ? 'По фильтрам событий нет'
                      : 'Последнее: ${shortMoment(person.last)}',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
