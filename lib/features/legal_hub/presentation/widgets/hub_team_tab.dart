import 'package:flutter/material.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';
import '../bloc/hub_cubit.dart';
import '../hub_ui.dart';

class HubTeamTab extends StatefulWidget {
  const HubTeamTab({
    super.key,
    required this.state,
    required this.cubit,
    required this.repository,
    required this.onOpen,
  });

  final HubState state;
  final HubCubit cubit;
  final HubRepository repository;
  final ValueChanged<HubPerson> onOpen;

  @override
  State<HubTeamTab> createState() => _HubTeamTabState();
}

class _HubTeamTabState extends State<HubTeamTab> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await action();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _grant(HubTeam team) => _run(() async {
    final List<HubPerson> all;
    try {
      all = await widget.repository.colleagues();
    } catch (e) {
      return userErrorText(e);
    }
    if (!mounted) return null;
    final known = {
      for (final person in team.members) person.id,
      for (final grant in team.grants) grant.person.id,
    };
    final person = await pickHubPerson(
      context,
      title: 'Временный доступ',
      subtitle: 'Сотрудник увидит задачи команды до выбранного дня',
      people: [
        for (final person in all)
          if (!known.contains(person.id)) person,
      ],
    );
    if (person == null || !mounted) return null;
    final now = DateTime.now();
    final until = await showAppDatePicker(
      context: context,
      initialDate: DateTime(now.year, now.month, now.day + 7),
      firstDate: now,
      lastDate: DateTime(now.year, now.month, now.day + 366),
      helpText: 'Доступ до',
    );
    if (until == null) return null;
    final error = await widget.cubit.grant(team, person, until);
    if (error == null && mounted) {
      context.showAppMessage('${person.name}: доступ до ${hubDate(until)}');
    }
    return error;
  });

  Future<void> _revoke(HubTeam team, HubGrant grant) async {
    final ok = await showAppConfirmSheet(
      context: context,
      title: 'Закрыть доступ?',
      message:
          '${hubPersonName(grant.person.id, const [], known: grant.person.name)}'
          ' больше не увидит задачи команды.',
      confirmLabel: 'Закрыть доступ',
      icon: Icons.person_remove_outlined,
      danger: true,
    );
    if (ok && mounted) await _run(() => widget.cubit.revoke(team, grant));
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return RefreshIndicator.adaptive(
      onRefresh: widget.cubit.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: PageInsets.list(context),
        children: [
          if (state.teamError case final error?)
            AppErrorBanner(error, onRetry: widget.cubit.load),
          if (_error case final error?) AppErrorBanner(error),
          if (state.teams.isEmpty)
            state.loading
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: AppSpinner()),
                  )
                : state.teamError != null
                ? const SizedBox.shrink()
                : const AppEmptyState(
                    icon: Icons.groups_outlined,
                    title: 'Вы пока не в команде',
                    text: 'Состав команд меняет администратор',
                  )
          else ...[
            _Totals(state.stats.totals),
            for (final team in state.teams) ..._team(context, team),
          ],
        ],
      ),
    );
  }

  List<Widget> _team(BuildContext context, HubTeam team) => [
    const SizedBox(height: 10),
    AppSectionTitle(team.name.isEmpty ? 'Команда' : team.name),
    for (final person in team.members)
      _Member(
        key: ValueKey('hub-member-${team.id}-${person.id}'),
        person: person,
        note: person.lead ? 'Руководитель' : '',
        load: widget.state.stats.people[person.id] ?? const HubLoad(),
        onTap: () => widget.onOpen(person),
      ),
    for (final grant in team.grants)
      _Member(
        key: ValueKey('hub-grant-${grant.id}'),
        person: grant.person,
        note: 'Доступ до ${hubDate(grant.expiresOn)}',
        load: widget.state.stats.people[grant.person.id] ?? const HubLoad(),
        onTap: () => widget.onOpen(grant.person),
        onRevoke: team.canManage && !_busy ? () => _revoke(team, grant) : null,
      ),
    if (team.canManage)
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _busy ? null : () => _grant(team),
          icon: const AppIcon(Icons.person_add_alt_1_outlined, size: 18),
          label: const Text('Дать временный доступ'),
        ),
      ),
  ];
}

class _Totals extends StatelessWidget {
  const _Totals(this.totals);

  final HubTotals totals;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tiles = [
      ('Открыто', totals.open, null),
      ('Просрочено', totals.overdue, hubRed),
      ('Срок на неделе', totals.dueWeek, null),
      ('На проверке', totals.review, null),
      ('На доработке', totals.changes, hubAmber),
      ('Готово за 30 дней', totals.done30, null),
      ('Возвратов за 30 дней', totals.returned30, null),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? 4 : 2;
        final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, value, color) in tiles)
              Container(
                width: width,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Expanded(child: AppHint(label)),
                    const SizedBox(width: 8),
                    Text(
                      '$value',
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: color == null || value == 0
                            ? scheme.onSurface
                            : context.readableInk(color),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Member extends StatelessWidget {
  const _Member({
    super.key,
    required this.person,
    required this.note,
    required this.load,
    required this.onTap,
    this.onRevoke,
  });

  final HubPerson person;
  final String note;
  final HubLoad load;
  final VoidCallback onTap;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) => HubPanel(
    onTap: onTap,
    child: Row(
      children: [
        HubAvatar(id: person.id, name: person.name),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hubPersonName(person.id, const [], known: person.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (note.isNotEmpty) AppHint(note),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  AppTag(label: 'Открыто: ${load.open}', color: hubBlue),
                  if (load.overdue > 0)
                    AppTag(label: 'Просрочено: ${load.overdue}', color: hubRed),
                  if (load.review > 0)
                    AppTag(
                      label: 'На проверке: ${load.review}',
                      color: hubAmber,
                    ),
                ],
              ),
            ],
          ),
        ),
        if (onRevoke case final onRevoke?)
          IconButton(
            tooltip: 'Закрыть доступ',
            onPressed: onRevoke,
            icon: const AppIcon(Icons.person_remove_outlined, size: 20),
          ),
      ],
    ),
  );
}
