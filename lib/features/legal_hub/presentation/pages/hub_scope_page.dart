import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';
import '../bloc/hub_cubit.dart';
import '../widgets/hub_open.dart';
import '../widgets/hub_task_tile.dart';

class HubScopePage extends StatelessWidget {
  const HubScopePage({
    super.key,
    required this.repository,
    required this.device,
    required this.title,
    required this.include,
    this.matter,
  });

  final HubRepository repository;
  final FileDevice device;
  final String title;
  final bool Function(HubTask task) include;
  final HubMatter? matter;

  @override
  Widget build(BuildContext context) => BlocBuilder<HubCubit, HubState>(
    builder: (context, state) {
      final cubit = context.read<HubCubit>();
      final groups = hubByColumn(
        [
          for (final task in state.tasks)
            if (!task.archived && include(task)) task,
        ],
        state.columns,
        DateTime.now(),
      );
      return Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            if (matter case final matter?)
              IconButton(
                tooltip: 'Новая задача',
                onPressed: () => createHubTask(
                  context,
                  cubit: cubit,
                  repository: repository,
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
                header: [
                  if (state.error case final error?)
                    AppErrorBanner(error, onRetry: cubit.load),
                  if (groups.isEmpty && !state.loading && state.error == null)
                    const AppEmptyState(
                      icon: Icons.task_alt_rounded,
                      title: 'Задач нет',
                    ),
                ],
                onOpen: (task) => openHubTask(
                  context,
                  cubit: cubit,
                  repository: repository,
                  device: device,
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
