import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';
import '../bloc/hub_cubit.dart';
import '../bloc/hub_task_cubit.dart';
import 'hub_create_form.dart';
import 'hub_task_sheet.dart';

Future<void> openHubTask(
  BuildContext context, {
  required HubCubit cubit,
  required HubRepository repository,
  required FileDevice device,
  required HubTask task,
}) => showAppSheet<void>(
  context: context,
  expand: true,
  builder: (_) => BlocProvider(
    create: (_) => HubTaskCubit(
      repository: repository,
      task: task,
      onChanged: cubit.put,
      changes: cubit.changes,
    ),
    child: HubTaskSheet(
      repository: repository,
      device: device,
      user: cubit.user,
      columns: cubit.state.columns,
      teams: cubit.state.teams,
    ),
  ),
);

Future<void> createHubTask(
  BuildContext context, {
  required HubCubit cubit,
  required HubRepository repository,
  HubMatter? matter,
}) async {
  final task = await showAppSheet<HubTask>(
    context: context,
    builder: (_) => HubCreateForm(
      repository: repository,
      user: cubit.user,
      teams: cubit.state.teams,
      onSave: cubit.create,
      matter: matter,
    ),
  );
  if (task != null && context.mounted) {
    context.showAppMessage('Задача создана');
  }
}
