import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_access_logic.dart';
import '../../domain/file_admin_logic.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';
import 'audit_page.dart';
import 'document_access_page.dart';
import 'folder_access_page.dart';
import 'rule_sheet.dart';

List<RuleOption<FileLevel>> matterOptions() => [
  for (final level in matterRuleLevels)
    (
      value: level,
      label: matterLevelLabel(level),
      hint: matterLevelHint(level),
      icon: matterLevelIcon(level),
      color: matterLevelColor(level),
      enabled: true,
    ),
];

enum _Tab { people, folders, journal }

class MatterSecurityPage extends StatefulWidget {
  const MatterSecurityPage({
    super.key,
    required this.env,
    required this.matterId,
    required this.title,
    this.onFiles,
    this.onRequests,
  });

  final FilesEnv env;
  final String matterId;
  final String title;
  final VoidCallback? onFiles;
  final VoidCallback? onRequests;

  @override
  State<MatterSecurityPage> createState() => _MatterSecurityPageState();
}

class _MatterSecurityPageState extends State<MatterSecurityPage> {
  late final _cubit = FilesLoadCubit<MatterSecurity>(
    () => widget.env.access.security(widget.matterId),
  )..load();
  late final _journal = FilesLoadCubit<AuditPage>(
    () => widget.env.admin.audit(
      (
        query: '',
        actions: matterJournalActions,
        userId: null,
        matterId: widget.matterId,
      ),
      limit: 80,
      offset: 0,
    ),
  );
  final _search = TextEditingController();
  _Tab _tab = _Tab.people;
  PeopleFilter _filter = PeopleFilter.all;
  bool _onlySpecial = false;

  AccessScope get _scope => (target: AccessTarget.matter, id: widget.matterId);

  @override
  void dispose() {
    _cubit.close();
    _journal.close();
    _search.dispose();
    super.dispose();
  }

  void _select(_Tab tab) {
    setState(() => _tab = tab);
    if (tab == _Tab.journal) _journal.load();
  }

  Future<void> _change({
    required int userId,
    required String name,
    required MatterSecurity security,
    SecurityMember? member,
  }) async {
    final choice = await showRuleSheet<FileLevel>(
      context,
      title: name,
      subtitle: joinFacts([
        security.matter.name,
        member?.source.label ?? '',
        if (member?.grantedBy.isNotEmpty ?? false) 'Выдал ${member!.grantedBy}',
      ]),
      options: matterOptions(),
      selected: member?.level,
      terms: member?.terms ?? const RuleTerms(),
      resetLabel: member?.rule == null ? null : 'Убрать правило',
      notice: member == null
          ? 'Явное правило главнее назначения из учёта времени.'
          : '',
    );
    if (choice == null || !mounted) return;
    final level = choice.level;
    final step = level == null
        ? RuleStep.drop
        : matterRuleStep(
            source: member?.source,
            level: level,
            closed: security.matter.closed,
            terms: choice.terms,
          );
    if (step == RuleStep.keep) return;
    await filesAct(
      context,
      _cubit.run(
        () => step == RuleStep.drop
            ? widget.env.access.dropRule(_scope, userId)
            : widget.env.access.putRule(
                _scope,
                RuleInput(
                  userId: userId,
                  userName: name,
                  level: level!.name,
                  terms: choice.terms,
                ),
              ),
      ),
      'Права обновлены',
    );
  }

  Future<void> _grant(MatterSecurity security) async {
    final person = await pickStaff(
      context,
      widget.env.access,
      title: 'Выдать доступ',
      without: {for (final member in security.members) member.userId},
    );
    if (person == null || !mounted) return;
    await _change(userId: person.id, name: person.name, security: security);
  }

  Future<void> _resume(SecurityMember member) => filesAct(
    context,
    _cubit.run(
      () => widget.env.access.putRule(
        _scope,
        RuleInput(
          userId: member.userId,
          userName: member.name,
          level: member.level.name,
          terms: RuleTerms(note: member.terms.note, until: member.terms.until),
        ),
      ),
    ),
    'Права обновлены',
  );

  Future<void> _place(SecurityPlace place) async {
    await openFilesPage(
      context,
      place.folder
          ? FolderAccessPage(
              env: widget.env,
              folderId: place.id,
              title: place.name,
            )
          : DocumentAccessPage(
              env: widget.env,
              documentId: place.id,
              title: place.name,
            ),
    );
    await _cubit.load();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<
        FilesLoadCubit<MatterSecurity>,
        FilesLoadState<MatterSecurity>
      >(
        bloc: _cubit,
        builder: (context, state) => FilesScaffold(
          title: widget.title,
          actions: [
            if (widget.onFiles case final open?)
              IconButton(
                tooltip: 'Открыть файлы',
                onPressed: open,
                icon: const AppIcon(Icons.folder_open_rounded),
              ),
          ],
          child: Builder(
            builder: (context) => Column(
              children: [
                const SizedBox(height: 10),
                PageGutter(
                  child: SizedBox(
                    width: double.infinity,
                    child: AppSegmentedControl<_Tab>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: _Tab.people, label: Text('Люди')),
                        ButtonSegment(
                          value: _Tab.folders,
                          label: Text('Файлы'),
                        ),
                        ButtonSegment(
                          value: _Tab.journal,
                          label: Text('Журнал'),
                        ),
                      ],
                      selected: {_tab},
                      onSelectionChanged: (value) => _select(value.first),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: switch (_tab) {
                    _Tab.people => _people(context, state),
                    _Tab.folders => _folders(state),
                    _Tab.journal => _events(),
                  },
                ),
              ],
            ),
          ),
        ),
      );

  Widget _people(BuildContext context, FilesLoadState<MatterSecurity> state) {
    final security = state.data;
    final people = securityPeople(
      security?.members ?? const [],
      filter: _filter,
      query: _search.text,
    );
    return Column(
      children: [
        PageGutter(
          child: Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: _search,
                  hint: 'Поиск по списку…',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.person_add_alt_1_outlined,
                tooltip: 'Выдать доступ',
                filled: true,
                onPressed: () {
                  if (security != null) _grant(security);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ChoiceStrip(
          gutter: true,
          values: PeopleFilter.values,
          selected: _filter,
          label: (filter) => filter.label,
          onSelected: (filter) => setState(() => _filter = filter),
        ),
        Expanded(
          child: FilesList(
            loading: state.loading,
            error: state.error,
            onRefresh: _cubit.load,
            count: people.length,
            header: [
              if ((security?.pending ?? 0) > 0)
                NoticeCard(
                  text:
                      'По этому делу ждут решения запросы доступа: '
                      '${security!.pending}',
                  icon: Icons.lock_open_rounded,
                  color: filesAmber,
                  onTap: widget.onRequests,
                ),
              if (security != null) ...[
                AppHint(
                  joinFacts([
                    security.matter.closed
                        ? 'Закрыто · только просмотр'
                        : 'Открыто',
                    'с доступом: ${security.members.where((member) => member.effective != FileLevel.deny && member.effective != FileLevel.none).length}',
                  ]),
                ),
                const SizedBox(height: 4),
                const AppHint(
                  'Сотрудники видят в деле только загруженные ими файлы. Чтобы '
                  'открыть файлы коллег, выдайте доступ к папке.',
                ),
              ],
            ],
            empty: AppEmptyState(
              icon: Icons.person_search_outlined,
              title: security?.members.isEmpty ?? true
                  ? 'К делу пока никто не назначен'
                  : 'Нет сотрудников по текущему фильтру',
            ),
            builder: (context, index) => _member(people[index], security!),
          ),
        ),
      ],
    );
  }

  Widget _member(SecurityMember member, MatterSecurity security) {
    final paused = member.terms.suspended(DateTime.now());
    return FileRow(
      key: ValueKey('member-${member.userId}'),
      leading: AppSheetIconTile(
        icon: member.level == FileLevel.deny
            ? Icons.block_rounded
            : Icons.person_outline_rounded,
      ),
      title: member.name,
      subtitleLines: 6,
      subtitle: [
        member.position,
        member.partner
            ? 'Партнёры всегда видят всё дело'
            : joinFacts([
                member.source.label,
                if (member.grantedBy.isNotEmpty) 'Выдал ${member.grantedBy}',
              ]),
        termsLabel(member.terms),
      ].where((line) => line.isNotEmpty).join('\n'),
      tags: [
        AppTag(
          label: member.partner ? 'Партнёр' : matterLevelLabel(member.level),
          color: matterLevelColor(
            member.partner ? FileLevel.manage : member.level,
          ),
          icon: matterLevelIcon(
            member.partner ? FileLevel.manage : member.level,
          ),
        ),
      ],
      onTap: member.partner
          ? null
          : () => _change(
              userId: member.userId,
              name: member.name,
              security: security,
              member: member,
            ),
      trailing: paused && !member.partner
          ? TextButton(
              onPressed: () => _resume(member),
              child: const Text('Включить'),
            )
          : null,
    );
  }

  Widget _folders(FilesLoadState<MatterSecurity> state) {
    final security = state.data;
    final byId = {
      for (final place in security?.folders ?? const <SecurityPlace>[])
        place.id: place,
    };
    String path(SecurityPlace place) {
      final names = <String>[];
      final seen = <String>{};
      SecurityPlace? current = place.folder ? place : byId[place.parentId];
      while (current != null && seen.add(current.id)) {
        names.insert(0, current.name);
        current = byId[current.parentId];
      }
      return names.join(' / ');
    }

    final folders = [
      for (final place in byId.values)
        if (!_onlySpecial || place.special) place,
    ]..sort((a, b) => compareFileNames(path(a), path(b)));
    final documents = security?.documents ?? const <SecurityPlace>[];
    final rows = <Widget>[
      for (final place in folders) _placeRow(place, path(place)),
      if (documents.isNotEmpty) ...[
        const SizedBox(height: 14),
        const AppSectionTitle('Файлы с особым доступом'),
        for (final place in documents)
          _placeRow(
            place,
            joinFacts([
              path(place).isEmpty ? 'корень дела' : path(place),
              place.createdBy,
            ]),
          ),
      ],
    ];
    return FilesList(
      loading: state.loading,
      error: state.error,
      onRefresh: _cubit.load,
      count: rows.length,
      header: [
        const AppHint(
          'Нажмите на папку, чтобы настроить, кто видит все её файлы.',
        ),
        const SizedBox(height: 6),
        ChoiceStrip(
          values: const [false, true],
          selected: _onlySpecial,
          label: (only) => only ? 'Только с особым доступом' : 'Все папки',
          onSelected: (only) => setState(() => _onlySpecial = only),
        ),
      ],
      empty: AppEmptyState(
        icon: Icons.folder_open_rounded,
        title: byId.isEmpty
            ? 'Папки появятся, когда дело откроют в первый раз'
            : 'Папок с особым доступом нет',
      ),
      builder: (_, index) => rows[index],
    );
  }

  Widget _placeRow(SecurityPlace place, String path) => FileRow(
    key: ValueKey('place-${place.id}'),
    leading: FileBadge(kind: place.folder ? null : fileKindOf(place.name)),
    title: place.name,
    subtitle: joinFacts([
      if (path != place.name) path,
      if (place.folder && place.documents > 0) 'Файлов: ${place.documents}',
    ]),
    tags: [
      if (place.restricted)
        const AppTag(label: 'Конфиденциально', color: filesRed),
      if (place.entries > 0)
        AppTag(label: 'Правил: ${place.entries}', color: filesBlue),
      if (place.deny > 0)
        AppTag(label: 'Закрыто: ${place.deny}', color: filesRed),
      if (place.temporary > 0)
        AppTag(label: 'Временные: ${place.temporary}', color: filesAmber),
      if (!place.inherit)
        const AppTag(label: 'Без наследования', color: filesAmber),
    ],
    onTap: () => _place(place),
  );

  Widget _events() =>
      BlocBuilder<FilesLoadCubit<AuditPage>, FilesLoadState<AuditPage>>(
        bloc: _journal,
        builder: (context, state) {
          final events = state.data?.items ?? const <AuditEvent>[];
          return FilesList(
            loading: state.loading,
            error: state.error,
            onRefresh: _journal.load,
            count: events.length,
            empty: const AppEmptyState(
              icon: Icons.history_rounded,
              title: 'Изменений доступа пока не было',
            ),
            builder: (_, index) =>
                AuditRow(event: events[index], matter: false),
          );
        },
      );
}
