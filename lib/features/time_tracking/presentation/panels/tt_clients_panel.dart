import 'package:flutter/material.dart';

import '../../../../core/widgets/app_sheet.dart';

import '../../domain/entities/tt_catalog.dart';
import '../../domain/repositories/tt_settings_repository.dart';
import '../../time_tracking_composition.dart';

class TtClientsPanel extends StatefulWidget {
  const TtClientsPanel({super.key, this.repository});

  final TtSettingsRepository? repository;

  @override
  State<TtClientsPanel> createState() => _TtClientsPanelState();
}

class _TtClientsPanelState extends State<TtClientsPanel> {
  late final _repository =
      widget.repository ?? TimeTrackingRouteDependencies.of(context).settings;
  late Future<List<TtClient>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _repository.listClients(includeArchived: false);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: FutureBuilder<List<TtClient>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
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
          final items = snap.data ?? const [];
          if (items.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                Center(child: Text('Нет клиентов')),
              ],
            );
          }
          return ListView.separated(
            padding: EdgeInsets.fromLTRB(
              12,
              8,
              12,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, i) {
              final c = items[i];
              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  title: Text(c.name),
                  subtitle: Text(
                    c.id,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final projects = await _repository.listProjects(c.id);
                    if (!context.mounted) return;
                    await showAppSheet<void>(
                      context: context,
                      builder: (ctx) => AppSheetLayout(
                        header: AppSheetHeader(
                          icon: Icons.business_outlined,
                          caption: 'Клиент',
                          title: c.name,
                          subtitle: '${projects.length} проектов',
                        ),
                        body: projects.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Text(
                                  'У клиента пока нет проектов',
                                  textAlign: TextAlign.center,
                                ),
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final p in projects)
                                    AppSheetAction(
                                      icon: Icons.folder_outlined,
                                      label: p.label,
                                      trailing: const SizedBox.shrink(),
                                      onTap: () {},
                                    ),
                                ],
                              ),
                        footer: const AppSheetCancelButton(label: 'Закрыть'),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
