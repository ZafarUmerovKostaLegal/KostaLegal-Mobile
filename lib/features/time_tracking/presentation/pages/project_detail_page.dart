import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/timesheet_project_option.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../../time_tracking_composition.dart';

class ProjectDetailPage extends StatefulWidget {
  const ProjectDetailPage({
    super.key,
    required this.projectId,
    this.repository,
  });

  final String projectId;
  final TimeTrackingRepository? repository;

  @override
  State<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<ProjectDetailPage> {
  late final _repository =
      widget.repository ?? TimeTrackingRouteDependencies.of(context).tracking;
  TimesheetProjectOption? _project;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) {
      setState(() {
        _loading = false;
        _error = 'Нет авторизации';
      });
      return;
    }
    final result = await _repository.loadTimesheetProjects(
      authUserId: auth.user.id,
      includeClosed: true,
    );
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (list) {
        TimesheetProjectOption? found;
        for (final p in list) {
          if (p.id == widget.projectId) {
            found = p;
            break;
          }
        }
        setState(() {
          _loading = false;
          _project = found;
          if (found == null) _error = 'Проект не найден в вашем доступе';
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Проект'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.timeTracking);
            }
          },
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!, textAlign: TextAlign.center))
          : ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Text(
                  _project!.name,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Клиент: ${_project!.clientName}'),
                Text('Валюта: ${_project!.currency}'),
                if (_project!.isPaused) const Text('Статус: на паузе'),
                if (_project!.isArchived) const Text('Статус: архив'),
                const SizedBox(height: 16),
                Text(
                  'ID: ${_project!.id}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}
