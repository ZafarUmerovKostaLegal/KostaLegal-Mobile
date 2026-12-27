import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../bloc/hub_day_cubit.dart';
import '../hub_ui.dart';
import 'hub_task_sections.dart';

class HubDayTab extends StatefulWidget {
  const HubDayTab({super.key, required this.people, required this.onTask});

  final List<HubPerson> people;
  final ValueChanged<String> onTask;

  @override
  State<HubDayTab> createState() => _HubDayTabState();
}

class _HubDayTabState extends State<HubDayTab> {
  final _open = <int>{};

  HubDayCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  Future<void> _pick(DateTime day) async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(_cubit.today.year - 5),
      lastDate: _cubit.today,
      helpText: 'День',
    );
    if (picked != null && mounted) _cubit.show(picked);
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<HubDayCubit, HubDayState>(
    builder: (context, state) {
      final today = state.day == _cubit.today;
      return Column(
        children: [
          PageGutter(
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Предыдущий день',
                  onPressed: () => _cubit.shift(-1),
                  icon: const AppIcon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () => _pick(state.day),
                    child: Text(
                      today
                          ? 'Сегодня, ${hubDate(state.day)}'
                          : hubDate(state.day),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Следующий день',
                  onPressed: today ? null : () => _cubit.shift(1),
                  icon: const AppIcon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 6,
            child: state.loading && state.people.isNotEmpty
                ? const LinearProgressIndicator(minHeight: 2)
                : null,
          ),
          Expanded(
            child: RefreshIndicator.adaptive(
              onRefresh: _cubit.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: PageInsets.list(context),
                children: [
                  if (state.error case final error?)
                    AppErrorBanner(error, onRetry: _cubit.load),
                  if (state.timeDenied)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: AppHint(
                        'Учёт времени недоступен — показаны только задачи.',
                      ),
                    ),
                  if (state.people.isEmpty)
                    state.loading
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: Center(child: AppSpinner()),
                          )
                        : state.error != null
                        ? const SizedBox.shrink()
                        : const AppEmptyState(
                            icon: Icons.today_outlined,
                            title: 'Показывать некого',
                            text:
                                'В ваших командах нет сотрудников для '
                                'просмотра.',
                          ),
                  for (final person in state.people)
                    _person(context, person, state.timeDenied),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _person(BuildContext context, HubDayPerson person, bool timeDenied) {
    final scheme = Theme.of(context).colorScheme;
    final name = hubPersonName(person.id, widget.people, known: person.name);
    final open = _open.contains(person.id);
    final summary = [
      if (!timeDenied)
        person.hours > 0 ? '${hubHours(person.hours)} ч' : 'Время не внесено',
      person.events.isEmpty
          ? 'Действий с задачами нет'
          : 'Действий: ${person.events.length}',
    ].join(' · ');
    return HubPanel(
      key: ValueKey('hub-day-${person.id}'),
      onTap: person.active
          ? () => setState(() {
              if (!_open.remove(person.id)) _open.add(person.id);
            })
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HubAvatar(id: person.id, name: name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    AppHint(summary),
                  ],
                ),
              ),
              if (person.active)
                AppIcon(
                  open
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
          if (open) ...[
            if (person.entries.isNotEmpty) ...[
              const SizedBox(height: 12),
              const AppSectionTitle('Время'),
              for (final entry in person.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.project.isEmpty
                                  ? 'Без проекта'
                                  : entry.project,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (entry.task.isNotEmpty) AppHint(entry.task),
                            if (entry.note.isNotEmpty) AppHint(entry.note),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${hubHours(entry.hours)} ч',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (person.events.isNotEmpty) ...[
              const SizedBox(height: 12),
              const AppSectionTitle('Задачи'),
              for (final event in person.events)
                HubEventTile(
                  key: ValueKey('hub-event-${event.id}'),
                  event: event,
                  onTap: event.taskId.isEmpty
                      ? null
                      : () => widget.onTask(event.taskId),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
