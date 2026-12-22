import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/timesheet_project_option.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../../time_tracking_composition.dart';

class TtProjectsPanel extends StatefulWidget {
  const TtProjectsPanel({super.key, this.repository});

  final TimeTrackingRepository? repository;

  @override
  State<TtProjectsPanel> createState() => _TtProjectsPanelState();
}

class _TtProjectsPanelState extends State<TtProjectsPanel> {
  late final _repository =
      widget.repository ?? TimeTrackingRouteDependencies.of(context).tracking;
  Future<List<TimesheetProjectOption>>? _future;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reload();
    });
  }

  void _reload() {
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;
    setState(() {
      _future = _repository
          .loadTimesheetProjects(authUserId: auth.user.id, includeClosed: true)
          .then((r) => r.fold((f) => throw Exception(f.message), (v) => v));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Поиск проектов…',
              prefixIcon: const Icon(Icons.search, size: 18),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => _reload(),
            child: FutureBuilder<List<TimesheetProjectOption>>(
              future: _future,
              builder: (context, snap) {
                if (_future == null ||
                    snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Ошибка: ${snap.error}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  );
                }
                var items = snap.data ?? const <TimesheetProjectOption>[];
                if (_query.isNotEmpty) {
                  items = items
                      .where(
                        (p) =>
                            p.name.toLowerCase().contains(_query) ||
                            p.clientName.toLowerCase().contains(_query),
                      )
                      .toList();
                }
                if (items.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      Center(child: Text('Нет проектов')),
                    ],
                  );
                }
                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    0,
                    12,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, i) {
                    final p = items[i];
                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        title: Text(p.name),
                        subtitle: Text(p.clientName),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (p.isPaused)
                              const _Badge(
                                label: 'Pause',
                                color: Color(0xFFF59E0B),
                              ),
                            if (p.isArchived)
                              const _Badge(
                                label: 'Arch',
                                color: Color(0xFF94A3B8),
                              ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                        onTap: () =>
                            context.push(AppRoutes.projectDetailPath(p.id)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: TextStyle(fontSize: 10, color: color)),
    );
  }
}
