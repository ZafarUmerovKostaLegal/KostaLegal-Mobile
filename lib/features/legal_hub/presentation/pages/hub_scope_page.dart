import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_member_stats.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';
import '../bloc/hub_cubit.dart';
import '../widgets/hub_member_board.dart';
import '../widgets/hub_open.dart';
import '../widgets/hub_task_tile.dart';

class HubScopePage extends StatefulWidget {
  const HubScopePage({
    super.key,
    required this.repository,
    required this.device,
    required this.title,
    required this.include,
    this.matter,
    this.stats = false,
  });

  final HubRepository repository;
  final FileDevice device;
  final String title;
  final bool Function(HubTask task) include;
  final HubMatter? matter;
  final bool stats;

  @override
  State<HubScopePage> createState() => _HubScopePageState();
}

class _HubScopePageState extends State<HubScopePage> {
  bool _stats = false;

  @override
  Widget build(BuildContext context) => BlocBuilder<HubCubit, HubState>(
    builder: (context, state) {
      final cubit = context.read<HubCubit>();
      final now = DateTime.now();
      final tasks = [
        for (final task in state.tasks)
          if (!task.archived && widget.include(task)) task,
      ];
      final groups = _stats
          ? hubByDue(hubActiveTasks(tasks), now)
          : hubByColumn(tasks, state.columns, now);
      final empty = groups.isEmpty && !state.loading && state.error == null;
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            if (widget.matter case final matter?)
              IconButton(
                tooltip: 'Новая задача',
                onPressed: () => createHubTask(
                  context,
                  cubit: cubit,
                  repository: widget.repository,
                  matter: matter,
                ),
                icon: const AppIcon(Icons.add_rounded),
              ),
          ],
        ),
        body: ResponsivePageBody(
          edgeToEdge: true,
          child: Builder(
            builder: (context) => RefreshIndicator.adaptive(
              onRefresh: cubit.load,
              child: HubTaskList(
                padding: PageInsets.list(context),
                groups: groups,
                columns: state.columns,
                showColumn: _stats,
                header: [
                  if (widget.stats) ...[
                    AppSegmentedControl<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('Задачи')),
                        ButtonSegment(value: true, label: Text('Статистика')),
                      ],
                      selected: {_stats},
                      onSelectionChanged: (value) =>
                          setState(() => _stats = value.first),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (state.error case final error?)
                    AppErrorBanner(error, onRetry: cubit.load),
                  if (_stats)
                    HubMemberBoard(
                      stats: hubMemberStats(tasks, state.columns, now),
                    ),
                  if (empty)
                    const AppEmptyState(
                      icon: Icons.task_alt_rounded,
                      title: 'Задач нет',
                    ),
                ],
                onOpen: (task) => openHubTask(
                  context,
                  cubit: cubit,
                  repository: widget.repository,
                  device: widget.device,
                  task: task,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
