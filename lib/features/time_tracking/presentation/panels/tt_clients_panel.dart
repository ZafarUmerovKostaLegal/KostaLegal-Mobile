import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../../file_manager/presentation/files_ui.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/tt_projects_logic.dart';
import '../../time_tracking_composition.dart';
import '../bloc/tt_catalog_cubit.dart';
import '../projects_env.dart';
import '../tt_projects_ui.dart';
import '../widgets/tt_client_form.dart';
import '../widgets/tt_client_sheet.dart';

class TtClientsPanel extends StatelessWidget {
  const TtClientsPanel({super.key, required this.canManage, this.env});

  final bool canManage;
  final ProjectsEnv? env;

  @override
  Widget build(BuildContext context) {
    final env = this.env ?? TimeTrackingRouteDependencies.of(context).projects!;
    return BlocProvider(
      create: (_) => TtCatalogCubit(env)..load(),
      child: _ClientsView(canManage: canManage, env: env),
    );
  }
}

class _ClientsView extends StatefulWidget {
  const _ClientsView({required this.canManage, required this.env});

  final bool canManage;
  final ProjectsEnv env;

  @override
  State<_ClientsView> createState() => _ClientsViewState();
}

class _ClientsViewState extends State<_ClientsView> {
  final _search = TextEditingController();
  String _query = '';
  bool _archived = false;

  TtCatalogCubit get _cubit => context.read();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(ClientInfo client) async {
    final choice = await showClientSheet(
      context,
      client.id,
      canManage: widget.canManage,
      now: widget.env.now(),
    );
    if (choice == null || !mounted) return;
    if (choice.project case final project?) {
      await openProject(context, project);
    } else {
      await openNewProject(context, clientId: client.id);
    }
    if (mounted) await _cubit.load();
  }

  @override
  Widget build(BuildContext context) => ResponsivePageBody(
    edgeToEdge: true,
    child: BlocBuilder<TtCatalogCubit, TtCatalogState>(
      builder: (context, state) {
        final clients = filterClients(
          state.clients,
          archived: _archived,
          query: _query,
        );
        final archived = state.clients.where((c) => c.archived).length;
        return Column(
          children: [
            const SizedBox(height: 10),
            PageGutter(
              child: Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: _search,
                      hint: 'Название, адрес или контакт',
                      onChanged: (query) => setState(() => _query = query),
                    ),
                  ),
                  if (widget.canManage) ...[
                    const SizedBox(width: 8),
                    AppToolButton(
                      icon: Icons.add_rounded,
                      tooltip: 'Новый клиент',
                      filled: true,
                      onPressed: () =>
                          showClientForm(context, onSave: _cubit.saveClient),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            PageGutter(
              child: SizedBox(
                width: double.infinity,
                child: AppSegmentedControl<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(
                        'Активные · ${state.clients.length - archived}',
                      ),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Архив · $archived'),
                    ),
                  ],
                  selected: {_archived},
                  onSelectionChanged: (value) =>
                      setState(() => _archived = value.first),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: FilesList(
                loading: state.loading,
                error: state.error,
                onRefresh: _cubit.load,
                count: clients.length,
                empty: AppEmptyState(
                  icon: Icons.business_outlined,
                  title: _query.trim().isNotEmpty
                      ? 'Никого не нашли'
                      : _archived
                      ? 'В архиве пусто'
                      : 'Клиентов пока нет',
                ),
                builder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ClientCard(
                    client: clients[index],
                    projects: state.projectsOf(clients[index].id).length,
                    onTap: () => _open(clients[index]),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({
    required this.client,
    required this.projects,
    required this.onTap,
  });

  final ClientInfo client;
  final int projects;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final details = client.details;
    final contact = [
      details.contactName,
      details.phone.isEmpty ? details.contactPhone : details.phone,
      details.email.isEmpty ? details.contactEmail : details.email,
    ].where((text) => text.isNotEmpty).join(' · ');
    return AdminCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  client.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: adminTitleStyle(context),
                ),
                if (contact.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    contact,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: adminNoteStyle(context),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  'Проектов: $projects · ${clientTerms(details)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: adminNoteStyle(context),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          AppIcon(
            Icons.chevron_right_rounded,
            size: 20,
            color: Theme.of(
              context,
            ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
          ),
        ],
      ),
    );
  }
}
