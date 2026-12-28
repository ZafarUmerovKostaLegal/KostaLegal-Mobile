import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_admin_logic.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_logic.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';

typedef _Cubit = FilesLoadCubit<AddinReport>;
typedef _State = FilesLoadState<AddinReport>;

class AddinPage extends StatefulWidget {
  const AddinPage({super.key, required this.env});

  final FilesEnv env;

  @override
  State<AddinPage> createState() => _AddinPageState();
}

class _AddinPageState extends State<AddinPage> {
  late final _cubit = _Cubit(widget.env.admin.addins)..load();
  late final Timer _timer;
  final _search = TextEditingController();
  AddinFilter _filter = AddinFilter.all;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      final life = WidgetsBinding.instance.lifecycleState;
      if (life == null || life == AppLifecycleState.resumed) _cubit.load();
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _cubit.close();
    _search.dispose();
    super.dispose();
  }

  void _show(AddinFilter filter) => setState(() => _filter = filter);

  @override
  Widget build(BuildContext context) => BlocBuilder<_Cubit, _State>(
    bloc: _cubit,
    builder: (context, state) {
      final report = state.data;
      final installs = report?.installs ?? const <AddinInstall>[];
      final people = addinPeople(installs);
      final query = _search.text.trim();
      final rows = <Widget>[
        for (final person in people)
          if (_filter.accepts(person) &&
              (query.isEmpty || fileMatches(person.name, query)))
            _person(person),
      ];
      final latest = latestAddin(installs);
      final failures = report?.failures ?? const <AddinFailure>[];
      return FilesScaffold(
        title: 'Kosta File',
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: _cubit.load,
            icon: const AppIcon(Icons.refresh_rounded),
          ),
        ],
        child: FilesList(
          loading: state.loading,
          error: state.error,
          onRefresh: _cubit.load,
          count: report == null ? 0 : rows.length + 1,
          header: [
            const SizedBox(height: 10),
            const AppHint(
              'Где открыта надстройка Kosta File: Outlook, Word, Excel и '
              'PowerPoint. «В сети» — панель открыта последние 10 минут.',
            ),
            const SizedBox(height: 10),
            if (report != null) ...[
              if (report.failed > 0)
                NoticeCard(
                  text:
                      'Неудачных попыток входа за 30 дней: ${report.failed} — '
                      'причины ниже',
                  icon: Icons.shield_outlined,
                  color: filesRed,
                ),
              CountGrid([
                CountTile(
                  '${report.online}',
                  'Сейчас в сети',
                  sub: 'сотрудников: ${report.onlineUsers}',
                  color: filesGreen,
                  onTap: () => _show(AddinFilter.online),
                ),
                CountTile(
                  '${report.users}',
                  'Сотрудников подключено',
                  sub: 'установок: ${report.total}',
                  onTap: () => _show(AddinFilter.all),
                ),
                CountTile(
                  '${people.where((person) => person.outdated).length}',
                  'Старая версия',
                  sub: latest.isEmpty ? '' : 'актуальная $latest',
                  color: filesAmber,
                  onTap: () => _show(AddinFilter.outdated),
                ),
                CountTile(
                  '${report.failed}',
                  'Неудачные входы',
                  sub: 'без единого входа: ${report.ssoProblems}',
                  color: filesRed,
                  onTap: () => _show(AddinFilter.problems),
                ),
              ]),
              const SizedBox(height: 14),
              const AppSectionTitle('Где работают'),
              for (final MapEntry(:key, :value) in addinHosts.entries)
                ShareBar(
                  label: value,
                  value: installs.where((row) => row.host == key).length,
                  total: installs.length,
                ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final MapEntry(:key, :value) in addinPlatforms.entries)
                    if (installs.where((row) => row.platform == key).length
                        case final count when count > 0)
                      AppTag(label: '$value: $count', color: filesGray),
                ],
              ),
              const SizedBox(height: 14),
              AppSearchField(
                controller: _search,
                hint: 'Найти сотрудника',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              ChoiceStrip(
                values: AddinFilter.values,
                selected: _filter,
                label: (filter) =>
                    '${filter.label} · ${people.where(filter.accepts).length}',
                onSelected: _show,
              ),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: AppHint(
                      people.isEmpty
                          ? 'Пока никто не подключался'
                          : 'Никого не найдено',
                    ),
                  ),
                ),
            ],
          ],
          empty: const SizedBox.shrink(),
          builder: (_, index) =>
              index < rows.length ? rows[index] : _failures(failures),
        ),
      );
    },
  );

  Widget _person(AddinPerson person) => FileRow(
    key: ValueKey('addin-${person.id}'),
    leading: AppSheetIconTile(
      icon: person.online
          ? Icons.check_circle_outline_rounded
          : Icons.person_outline_rounded,
    ),
    title: person.name,
    subtitleLines: 12,
    subtitle: [
      person.online ? 'в сети' : 'Активность: ${fileDate(person.lastSeen)}',
      for (final install in person.installs)
        joinFacts([
          addinHosts[install.host] ?? 'Office',
          addinPlatforms[install.platform] ?? '',
          if (install.version.isNotEmpty) 'v${install.version}',
          addinSignIns[install.signIn] ?? '',
        ]),
    ].join('\n'),
    tags: [
      if (person.online) const AppTag(label: 'В сети', color: filesGreen),
      if (person.problem)
        const AppTag(label: 'Проблема со входом', color: filesRed),
      if (person.outdated)
        const AppTag(label: 'Старая версия', color: filesAmber),
    ],
    onTap: () => _details(person),
  );

  Future<void> _details(AddinPerson person) => showAppSheet<void>(
    context: context,
    builder: (_) => AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.person_outline_rounded,
        title: person.name,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final install in person.installs)
            FileRow(
              leading: AppSheetIconTile(
                icon: install.online
                    ? Icons.check_circle_outline_rounded
                    : Icons.schedule_rounded,
              ),
              title: joinFacts([
                addinHosts[install.host] ?? 'Office',
                addinPlatforms[install.platform] ?? '',
              ]),
              subtitleLines: 12,
              subtitle: [
                joinFacts([
                  if (install.version.isNotEmpty) 'Версия ${install.version}',
                  if (install.officeVersion.isNotEmpty)
                    'Office ${install.officeVersion}',
                ]),
                joinFacts([
                  addinSignIns[install.signIn] ?? '',
                  if (addinSso[install.sso] case final sso?)
                    'единый вход: $sso',
                ]),
                install.ssoError,
                if (install.ip.isNotEmpty) 'IP ${install.ip}',
                install.online
                    ? 'в сети'
                    : 'Активность: ${fileDate(install.lastSeen)}',
              ].where((line) => line.isNotEmpty).join('\n'),
            ),
        ],
      ),
    ),
  );

  Widget _failures(List<AddinFailure> failures) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 18),
      const AppSectionTitle('Неудачные попытки входа'),
      if (failures.isEmpty) const AppHint('Все входы прошли успешно'),
      for (final failure in failures)
        FileRow(
          leading: const AppSheetIconTile(icon: Icons.shield_outlined),
          title: failure.email.isEmpty ? 'Почта неизвестна' : failure.email,
          subtitleLines: 10,
          subtitle: [
            failure.error,
            joinFacts([
              addinHosts[failure.host] ?? 'Office',
              addinPlatforms[failure.platform] ?? '',
              if (failure.version.isNotEmpty) 'v${failure.version}',
              if (failure.ip.isNotEmpty) 'IP ${failure.ip}',
              fileDate(failure.at),
            ]),
          ].where((line) => line.isNotEmpty).join('\n'),
        ),
    ],
  );
}
