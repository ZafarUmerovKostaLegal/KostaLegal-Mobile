import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_toolbar_scaffold.dart';
import '../../../../core/auth/org_roles.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/create_on_open.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/ticket_write.dart';
import '../bloc/tickets_list_bloc.dart';
import '../widgets/ticket_create_sheet.dart';
import '../widgets/tickets_list_widgets.dart';
import '../widgets/tickets_skeleton.dart';

class TicketsPage extends StatefulWidget {
  const TicketsPage({super.key, this.createOnOpen = false});

  final bool createOnOpen;

  @override
  State<TicketsPage> createState() => _TicketsPageState();
}

class _TicketsPageState extends State<TicketsPage> with CreateOnOpen {
  @override
  bool get createOnOpen => widget.createOnOpen;

  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  void _load() {
    final auth = context.read<AuthBloc>().state;
    if (auth is AuthAuthenticated) {
      context.read<TicketsListBloc>().add(
        TicketsListStarted(meId: auth.user.id, role: auth.user.role),
      );
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openFilters(TicketsListReady ready) async {
    final bloc = context.read<TicketsListBloc>();
    final result = await showTicketFiltersSheet(context: context, ready: ready);
    if (result == null) return;
    if (result.status != ready.statusFilter) {
      bloc.add(TicketsListStatusFilterChanged(result.status));
    }
    if (result.priority != ready.priorityFilter) {
      bloc.add(TicketsListPriorityFilterChanged(result.priority));
    }
  }

  Future<void> _openCreate(TicketsListReady ready) async {
    final bloc = context.read<TicketsListBloc>();
    String? createdUuid;
    final created = await showTicketCreateSheet(
      context: context,
      priorities: ready.priorities,
      onSubmit:
          ({
            required theme,
            required description,
            required category,
            required priority,
            attachmentPath,
            attachmentFileName,
          }) async {
            createdUuid = await bloc.create(
              CreateTicketInput(
                theme: theme,
                description: description,
                category: category,
                priority: priority,
                attachmentPath: attachmentPath,
                attachmentFileName: attachmentFileName,
              ),
            );
          },
    );
    final uuid = createdUuid;
    if (mounted && created == true && uuid != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Тикет создан')));
      context.push(AppRoutes.ticketDetailPath(uuid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bloc = context.read<TicketsListBloc>();

    return BlocConsumer<TicketsListBloc, TicketsListState>(
      listenWhen: (previous, current) =>
          current is TicketsListReady &&
          current.errorMessage != null &&
          (previous is! TicketsListReady ||
              previous.errorMessage != current.errorMessage),
      listener: (context, state) {
        if (state is TicketsListReady && !state.creating) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
      },
      builder: (context, state) {
        if (state is TicketsListLoading || state is TicketsListInitial) {
          return const TicketsSkeleton();
        }
        if (state is TicketsListFailure) {
          return _StateMessage(
            icon: Icons.cloud_off_rounded,
            color: scheme.error,
            title: 'Не удалось загрузить тикеты',
            text: state.message,
            action: FilledButton.tonal(
              onPressed: _load,
              child: const Text('Повторить'),
            ),
          );
        }

        final ready = state as TicketsListReady;
        if (ready.canCreate) openCreateOnce(() => _openCreate(ready));
        final isIt = isItOrgRole(ready.role);
        final visible = ready.visibleTickets;
        final stats = ready.stats;
        final open = stats.total - stats.closed - stats.impossible;
        final activeFilters =
            (ready.statusFilter != null ? 1 : 0) +
            (ready.priorityFilter != null ? 1 : 0);

        return AppToolbarScaffold(
          backgroundColor: Colors.transparent,
          toolbar: AppToolbarRow(
            search: AppSearchField(
              controller: _search,
              hint: 'Поиск по теме или описанию',
              onChanged: (value) => bloc.add(TicketsListSearchChanged(value)),
            ),
            actions: [
              AppToolButton(
                icon: Icons.tune_rounded,
                tooltip: 'Фильтры',
                badge: activeFilters,
                onPressed: () => _openFilters(ready),
              ),
            ],
          ),
          floatingActionButton: ready.canCreate
              ? AppFab(
                  onPressed: ready.creating ? null : () => _openCreate(ready),
                  tooltip: 'Новый тикет',
                  child: ready.creating
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: AppSpinner(
                            strokeWidth: 2,
                            color: scheme.onPrimary,
                          ),
                        )
                      : const AppIcon(Icons.add_rounded),
                )
              : null,
          body: RefreshIndicator.adaptive(
            onRefresh: () async {
              bloc.add(const TicketsListRefreshed());
              await Future<void>.delayed(const Duration(milliseconds: 350));
            },
            child: ResponsivePageBody(
              edgeToEdge: true,
              child: Builder(
                builder: (context) => CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: PageInsets.list(context, fab: true),
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  isIt ? 'Все тикеты' : 'Мои тикеты',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  stats.total == 0
                                      ? 'Обращений пока нет'
                                      : 'Активных $open из ${stats.total}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TicketKpiStrip(
                                  ready: ready,
                                  onSelect: (value) => bloc.add(
                                    TicketsListStatusFilterChanged(value),
                                  ),
                                ),
                                TicketActiveFilters(
                                  ready: ready,
                                  onClearStatus: () => bloc.add(
                                    const TicketsListStatusFilterChanged(null),
                                  ),
                                  onClearPriority: () => bloc.add(
                                    const TicketsListPriorityFilterChanged(
                                      null,
                                    ),
                                  ),
                                  onClearAll: () => bloc.add(
                                    const TicketsListFiltersCleared(),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  height: 3,
                                  child: ready.refreshing
                                      ? const LinearProgressIndicator()
                                      : null,
                                ),
                                const SizedBox(height: 6),
                              ],
                            ),
                          ),
                          if (ready.tickets.isEmpty)
                            SliverToBoxAdapter(
                              child: _StateMessage(
                                icon: Icons.confirmation_number_outlined,
                                color: scheme.primary,
                                title: 'Тикетов пока нет',
                                text: ready.canCreate
                                    ? 'Создайте обращение — IT-отдел возьмёт его в работу.'
                                    : 'Новые обращения появятся здесь.',
                              ),
                            )
                          else if (visible.isEmpty)
                            SliverToBoxAdapter(
                              child: _StateMessage(
                                icon: Icons.search_off_rounded,
                                color: scheme.onSurfaceVariant,
                                title: 'Ничего не найдено',
                                text: 'Измените запрос или сбросьте фильтры.',
                                action: TextButton(
                                  onPressed: () {
                                    _search.clear();
                                    bloc
                                      ..add(const TicketsListSearchChanged(''))
                                      ..add(const TicketsListFiltersCleared());
                                  },
                                  child: const Text('Сбросить всё'),
                                ),
                              ),
                            )
                          else
                            SliverList.separated(
                              itemCount: visible.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, i) => TicketCard(
                                ticket: visible[i],
                                ready: ready,
                                showAuthor: isIt,
                                onTap: () => context.push(
                                  AppRoutes.ticketDetailPath(visible[i].uuid),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.color,
    required this.title,
    this.text,
    this.action,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: AppIcon(icon, size: 30, color: color),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (text != null) ...[
            const SizedBox(height: 6),
            Text(
              text!,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}
