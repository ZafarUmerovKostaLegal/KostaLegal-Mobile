import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../../domain/security_logic.dart';
import '../bloc/security_cubit.dart';
import '../security_ui.dart';
import '../widgets/journal_tabs.dart';
import '../widgets/limits_sheet.dart';
import '../widgets/security_filter_sheet.dart';
import '../widgets/storage_tab.dart';

enum _Tab { events, files, people, storage }

enum _Do { limits, report }

class ItSecurityPage extends StatefulWidget {
  const ItSecurityPage({super.key, required this.env});

  final SecurityEnv env;

  @override
  State<ItSecurityPage> createState() => _ItSecurityPageState();
}

class _ItSecurityPageState extends State<ItSecurityPage> {
  final _search = TextEditingController();
  _Tab _tab = _Tab.events;
  late final Timer _poll;

  SecurityCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(widget.env.pollEvery, (_) => _tick());
  }

  @override
  void dispose() {
    _poll.cancel();
    _search.dispose();
    super.dispose();
  }

  void _tick() {
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    if (_tab == _Tab.storage || _cubit.state.events.loading) return;
    _cubit.loadEvents(quiet: true);
  }

  void _select(int index) {
    setState(() => _tab = _Tab.values[index]);
    if (_tab == _Tab.storage) _cubit.loadStorage();
  }

  Future<void> _filter() async {
    final state = _cubit.state;
    final filter = await showSecurityFilterSheet(
      context,
      state.filter,
      state.users,
      channels: _tab != _Tab.storage,
    );
    if (filter != null && mounted) {
      _cubit.apply(filter.withQuery(_cubit.state.filter.query));
    }
  }

  Future<void> _menu() async {
    final state = _cubit.state;
    final limits = state.limits.data;
    final shared = limits == null ? null : sharedLimit(limits);
    final action = await showAppActionSheet<_Do>(
      context: context,
      title: 'IT-безопасность',
      icon: Icons.shield_outlined,
      actions: [
        AppSheetActionItem(
          value: _Do.limits,
          icon: Icons.timelapse_rounded,
          label: 'Лимиты отправки',
          hint: limits == null
              ? null
              : shared == null
              ? 'Общий лимит не задан'
              : 'Общий лимит: $shared МБ в день',
        ),
        AppSheetActionItem(
          value: _Do.report,
          icon: Icons.picture_as_pdf_outlined,
          label: 'Скачать отчёт',
          hint: 'PDF по выбранным фильтрам',
          enabled: state.events.data != null,
        ),
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _Do.limits:
        await showLimitsSheet(context);
      case _Do.report:
        await saveSecurityReport(context, widget.env);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<SecurityCubit, SecurityState>(
        builder: (context, state) => AppTabScaffold(
          selectedIndex: _tab.index,
          onSelected: _select,
          items: const [
            FloatingNavItem(
              label: 'События',
              icon: Icons.event_note_outlined,
              selectedIcon: Icons.event_note_outlined,
            ),
            FloatingNavItem(
              label: 'Файлы',
              icon: Icons.description_outlined,
              selectedIcon: Icons.description_rounded,
            ),
            FloatingNavItem(
              label: 'Люди',
              icon: Icons.groups_outlined,
              selectedIcon: Icons.groups_rounded,
            ),
            FloatingNavItem(
              label: 'Хранилище',
              icon: Icons.storage_outlined,
              selectedIcon: Icons.storage_rounded,
            ),
          ],
          body: ResponsivePageBody(
            edgeToEdge: true,
            child: Column(
              children: [
                const SizedBox(height: 10),
                PageGutter(
                  child: Row(
                    children: [
                      Expanded(
                        child: AppSearchField(
                          controller: _search,
                          hint: switch (_tab) {
                            _Tab.people => 'Логин или компьютер',
                            _Tab.storage => 'Файл или пользователь',
                            _ => 'Файл, программа, папка',
                          },
                          onChanged: _cubit.search,
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppToolButton(
                        icon: Icons.tune_rounded,
                        tooltip: 'Фильтр',
                        badge: state.filter.count,
                        onPressed: _filter,
                      ),
                      const SizedBox(width: 8),
                      AppToolButton(
                        icon: Icons.more_vert_rounded,
                        tooltip: 'Ещё',
                        onPressed: _menu,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: switch (_tab) {
                    _Tab.events => EventsTab(env: widget.env, state: state),
                    _Tab.files => FilesTab(env: widget.env, state: state),
                    _Tab.people => PeopleTab(
                      state: state,
                      onPick: (user) {
                        _search.clear();
                        _cubit.apply(
                          state.filter.withQuery('').withUser(user.id),
                        );
                        _select(_Tab.events.index);
                      },
                    ),
                    _Tab.storage => StorageTab(env: widget.env, state: state),
                  },
                ),
              ],
            ),
          ),
        ),
      );
}
