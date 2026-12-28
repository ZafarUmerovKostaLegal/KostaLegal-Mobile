import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';
import '../bloc/hub_cubit.dart';
import '../bloc/hub_day_cubit.dart';
import '../widgets/hub_day_tab.dart';
import '../widgets/hub_layout_menu.dart';
import '../widgets/hub_open.dart';
import '../widgets/hub_projects_tab.dart';
import '../widgets/hub_task_tile.dart';
import '../widgets/hub_team_tab.dart';
import 'hub_scope_page.dart';

enum _Tab { tasks, review, projects, team, day }

class LegalHubPage extends StatefulWidget {
  const LegalHubPage({
    super.key,
    required this.repository,
    this.device = const PlatformFileDevice(),
  });

  final HubRepository repository;
  final FileDevice device;

  @override
  State<LegalHubPage> createState() => _LegalHubPageState();
}

class _LegalHubPageState extends State<LegalHubPage> {
  final _search = TextEditingController();
  late final _tabs = [
    for (final tab in _Tab.values)
      if (tab != _Tab.day || canSeeHubDay(_cubit.user)) tab,
  ];
  _Tab _tab = _Tab.tasks;
  HubFocus _focus = HubFocus.all;

  HubCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(HubTask task) => openHubTask(
    context,
    cubit: _cubit,
    repository: widget.repository,
    device: widget.device,
    task: task,
  );

  void _openById(String id) {
    final task = _cubit.state.tasks.where((row) => row.id == id).firstOrNull;
    if (task == null) {
      context.showAppMessage('Эта задача вам недоступна');
    } else {
      _open(task);
    }
  }

  void _scope(
    String title,
    bool Function(HubTask task) include, {
    HubMatter? matter,
    bool stats = false,
  }) {
    final cubit = _cubit;
    Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: HubScopePage(
            repository: widget.repository,
            device: widget.device,
            title: title,
            include: include,
            matter: matter,
            stats: stats,
          ),
        ),
      ),
    );
  }

  FloatingNavItem _item(_Tab tab, HubState state) => switch (tab) {
    _Tab.tasks => const FloatingNavItem(
      label: 'Задачи',
      icon: Icons.checklist_rounded,
      selectedIcon: Icons.checklist_rounded,
    ),
    _Tab.review => FloatingNavItem(
      label: 'Проверка',
      icon: Icons.how_to_reg_outlined,
      selectedIcon: Icons.how_to_reg_rounded,
      badgeCount: hubAwaitingMe(state.tasks, _cubit.user?.id),
    ),
    _Tab.projects => const FloatingNavItem(
      label: 'Проекты',
      icon: Icons.folder_outlined,
      selectedIcon: Icons.folder_rounded,
    ),
    _Tab.team => const FloatingNavItem(
      label: 'Команда',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded,
    ),
    _Tab.day => const FloatingNavItem(
      label: 'День',
      icon: Icons.today_outlined,
      selectedIcon: Icons.today_rounded,
    ),
  };

  @override
  Widget build(BuildContext context) => BlocBuilder<HubCubit, HubState>(
    builder: (context, state) => AppTabScaffold(
      items: [for (final tab in _tabs) _item(tab, state)],
      selectedIndex: _tabs.indexOf(_tab),
      onSelected: (index) => setState(() => _tab = _tabs[index]),
      body: ResponsivePageBody(
        edgeToEdge: true,
        child: Builder(
          builder: (context) => switch (_tab) {
            _Tab.tasks => _tasks(context, state),
            _Tab.review => _review(context, state),
            _Tab.projects => HubProjectsTab(
              state: state,
              cubit: _cubit,
              onOpen: (project) => _scope(
                project.name.isEmpty ? 'Без проекта' : project.name,
                (task) => hubProjectKey(task) == project.id,
                matter: state.tasks.any((task) => task.projectId == project.id)
                    ? HubMatter(id: project.id, name: project.name)
                    : null,
              ),
            ),
            _Tab.team => HubTeamTab(
              state: state,
              cubit: _cubit,
              repository: widget.repository,
              onOpen: (person) => _scope(
                hubPersonName(person.id, const [], known: person.name),
                (task) => isHubAssignee(task, person.id),
                stats: true,
              ),
            ),
            _Tab.day => BlocProvider(
              create: (_) => HubDayCubit(
                repository: widget.repository,
                today: DateTime.now(),
              ),
              child: HubDayTab(
                people: hubMates(state.teams),
                onTask: _openById,
              ),
            ),
          },
        ),
      ),
    ),
  );

  List<Widget> _notices(
    HubState state, {
    required bool empty,
    required Widget placeholder,
  }) => [
    if (state.error case final error?)
      AppErrorBanner(error, onRetry: _cubit.load),
    if (empty)
      if (state.loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: AppSpinner()),
        )
      else if (state.error == null)
        placeholder,
  ];

  Widget _tasks(BuildContext context, HubState state) {
    final now = DateTime.now();
    final mine = [
      for (final task in state.tasks)
        if (isHubAssignee(task, _cubit.user?.id)) task,
    ];
    final shown = hubVisible(
      mine,
      now: now,
      focus: _focus,
      search: _search.text,
    );
    final untouched = _focus == HubFocus.all && _search.text.trim().isEmpty;
    return Column(
      children: [
        PageGutter(
          child: Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: _search,
                  hint: 'Задача, проект, сотрудник',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.view_kanban_outlined,
                tooltip: 'Колонки доски',
                onPressed: () => editHubColumns(context, _cubit),
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.add_rounded,
                tooltip: 'Новая задача',
                filled: true,
                onPressed: () => createHubTask(
                  context,
                  cubit: _cubit,
                  repository: widget.repository,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: ListView(
            padding: PageInsets.horizontal(context),
            scrollDirection: Axis.horizontal,
            children: [
              for (final focus in HubFocus.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(focus.label),
                    selected: focus == _focus,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _focus = focus),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: RefreshIndicator.adaptive(
            onRefresh: _cubit.load,
            child: HubTaskList(
              padding: PageInsets.list(context),
              groups: hubByColumn(shown, state.columns, now),
              columns: state.columns,
              onOpen: _open,
              header: _notices(
                state,
                empty: shown.isEmpty,
                placeholder: AppEmptyState(
                  icon: Icons.task_alt_rounded,
                  title: 'Задач нет',
                  text: untouched
                      ? 'Когда вам назначат задачу, она появится здесь.'
                      : 'Попробуйте изменить поиск или фильтр',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _review(BuildContext context, HubState state) {
    final groups = hubByDue(
      hubQueue(state.tasks, _cubit.user?.id),
      DateTime.now(),
    );
    return RefreshIndicator.adaptive(
      onRefresh: _cubit.load,
      child: HubTaskList(
        padding: PageInsets.list(context),
        groups: groups,
        columns: state.columns,
        showColumn: true,
        onOpen: _open,
        header: _notices(
          state,
          empty: groups.isEmpty,
          placeholder: const AppEmptyState(
            icon: Icons.how_to_reg_outlined,
            title: 'Очередь пуста',
            text: 'Новых документов на проверку нет.',
          ),
        ),
      ),
    );
  }
}
