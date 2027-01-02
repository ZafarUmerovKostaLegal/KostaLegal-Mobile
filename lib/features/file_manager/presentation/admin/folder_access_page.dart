import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_toolbar_scaffold.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_access_logic.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_logic.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';
import 'rule_sheet.dart';

typedef _Cubit = FilesLoadCubit<FolderAccess>;
typedef _State = FilesLoadState<FolderAccess>;

class FolderAccessPage extends StatefulWidget {
  const FolderAccessPage({
    super.key,
    required this.env,
    required this.folderId,
    required this.title,
  });

  final FilesEnv env;
  final String folderId;
  final String title;

  @override
  State<FolderAccessPage> createState() => _FolderAccessPageState();
}

class _FolderAccessPageState extends State<FolderAccessPage> {
  late final _cubit = _Cubit(() => widget.env.access.folder(widget.folderId))
    ..load();
  final _search = TextEditingController();

  AccessScope get _scope => (target: AccessTarget.folder, id: widget.folderId);

  @override
  void dispose() {
    _cubit.close();
    _search.dispose();
    super.dispose();
  }

  Future<void> _put(AccessScope scope, RuleInput rule) => filesAct(
    context,
    _cubit.run(() => widget.env.access.putRule(scope, rule)),
    'Доступ обновлён',
  );

  Future<void> _drop(AccessScope scope, int userId) => filesAct(
    context,
    _cubit.run(() => widget.env.access.dropRule(scope, userId)),
    'Доступ обновлён',
  );

  Future<void> _change(FolderMember member) async {
    final locked = folderLocked(member);
    final rule = member.rule;
    final inherited = member.inherited;
    final choice = await showRuleSheet<ShareLevel>(
      context,
      title: member.name,
      subtitle: widget.title,
      options: shareOptions(folderRuleLevels, locked: locked),
      selected: folderSelection(member, DateTime.now()),
      terms: rule?.terms ?? const RuleTerms(),
      resetLabel: rule == null ? null : 'Убрать правило',
      notice: locked
          ? 'Папка закрыта выше по дереву — сначала откройте её там.'
          : inherited == null
          ? ''
          : '${inherited.level.label}: унаследовано от '
                '«${inherited.folderName}».',
    );
    if (choice == null || !mounted) return;
    final level = choice.level;
    final step = level == null
        ? RuleStep.drop
        : folderRuleStep(member, level, choice.terms);
    if (step == RuleStep.drop) return _drop(_scope, member.userId);
    if (step == RuleStep.put) {
      return _put(
        _scope,
        RuleInput(
          userId: member.userId,
          userName: member.name,
          level: level!.name,
          terms: choice.terms,
        ),
      );
    }
  }

  Future<void> _add(FolderAccess access) async {
    final person = await pickStaff(
      context,
      widget.env.access,
      title: 'Добавить сотрудника',
      without: {for (final member in access.members) member.userId},
    );
    if (person == null || !mounted) return;
    final choice = await showRuleSheet<ShareLevel>(
      context,
      title: person.name,
      subtitle: widget.title,
      options: shareOptions(folderRuleLevels.skip(1).toList()),
      selected: ShareLevel.read,
      notice:
          'Можно добавить человека не из команды дела: он увидит только эту '
          'папку и её подпапки.',
    );
    final level = choice?.level;
    if (level == null || !mounted) return;
    await _put(
      _scope,
      RuleInput(
        userId: person.id,
        userName: person.name,
        level: level.name,
        terms: choice!.terms,
      ),
    );
  }

  Future<void> _files(FolderMember member) async {
    await showAppSheet<void>(
      context: context,
      expand: true,
      builder: (_) => BlocBuilder<_Cubit, _State>(
        bloc: _cubit,
        builder: (context, state) {
          final access = state.data;
          final current = access?.members
              .where((row) => row.userId == member.userId)
              .firstOrNull;
          return AppSheetLayout(
            header: AppSheetHeader(
              icon: Icons.description_outlined,
              title: 'Доступ к файлам',
              subtitle: member.name,
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppHint(
                  'Выберите доступ к отдельному файлу — он главнее прав папки.',
                ),
                if (current != null)
                  for (final file in access!.documents)
                    _file(context, current, file),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _file(BuildContext context, FolderMember member, ShareFile file) {
    final (:level, :fixed, :ruled) = folderFileLevel(member, file);
    return FileRow(
      key: ValueKey('share-file-${file.id}'),
      leading: FileBadge(kind: file.kind),
      title: file.name,
      subtitle: joinFacts([
        file.createdBy,
        if (file.restricted) 'конфиденциальный',
        fixed
            ? ''
            : ruled
            ? 'Отдельное правило'
            : 'По папке',
      ]),
      tags: [
        AppTag(
          label: level.label,
          color: shareColor(level),
          icon: shareIcon(level),
        ),
      ],
      onTap: fixed
          ? null
          : () => _fileRule(context, member, file, level, ruled),
    );
  }

  Future<void> _fileRule(
    BuildContext context,
    FolderMember member,
    ShareFile file,
    ShareLevel level,
    bool ruled,
  ) async {
    final picked = await showAppActionSheet<(ShareLevel?,)>(
      context: context,
      title: file.name,
      caption: member.name,
      icon: Icons.lock_person_outlined,
      actions: [
        AppSheetActionItem(
          value: (null,),
          icon: Icons.folder_outlined,
          label: 'По папке',
          selected: !ruled,
        ),
        for (final option in fileRuleLevels)
          AppSheetActionItem(
            value: (option,),
            icon: shareIcon(option),
            label: option.label,
            hint: fileLevelHint(option),
            selected: ruled && option == level,
            danger: option == ShareLevel.deny,
          ),
      ],
    );
    if (picked == null || !mounted) return;
    final scope = (target: AccessTarget.document, id: file.id);
    final next = picked.$1;
    if (next == null) {
      if (ruled) await _drop(scope, member.userId);
      return;
    }
    if (ruled && next == level) return;
    await _put(
      scope,
      RuleInput(userId: member.userId, userName: member.name, level: next.name),
    );
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<_Cubit, _State>(
    bloc: _cubit,
    builder: (context, state) {
      final access = state.data;
      final query = _search.text.trim();
      final members = [
        for (final member in access?.members ?? const <FolderMember>[])
          if (query.isEmpty ||
              fileMatches('${member.name} ${member.position}', query))
            member,
      ];
      return FilesScaffold(
        toolbar: AppToolbarRow(
          search: AppSearchField(
            controller: _search,
            hint: 'Найти сотрудника…',
            onChanged: (_) => setState(() {}),
          ),
        ),
        title: widget.title,
        actions: [
          IconButton(
            tooltip: 'Добавить сотрудника',
            onPressed: access == null ? null : () => _add(access),
            icon: const AppIcon(Icons.person_add_alt_1_outlined),
          ),
        ],
        child: FilesList(
          loading: state.loading,
          error: state.error,
          onRefresh: _cubit.load,
          count: members.length,
          header: [
            const SizedBox(height: 10),
            if (access != null)
              if (access.parentId == null)
                const AppHint(
                  'Правила этой папки действуют и во всех её подпапках, пока '
                  'подпапка наследует доступ.',
                )
              else
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: access.inherit,
                  title: Text('Наследовать доступ от «${access.parentName}»'),
                  subtitle: AppHint(
                    access.inherit
                        ? 'Права родительской папки действуют и здесь.'
                        : 'Права родительской папки здесь не действуют, '
                              'работают только правила ниже.',
                  ),
                  onChanged: state.loading
                      ? null
                      : (on) => filesAct(
                          context,
                          _cubit.run(
                            () => widget.env.access.inherit(
                              widget.folderId,
                              on: on,
                            ),
                          ),
                          'Доступ обновлён',
                        ),
                ),
          ],
          empty: const AppEmptyState(
            icon: Icons.person_search_outlined,
            title: 'Нет сотрудников',
          ),
          builder: (_, index) => _member(members[index], access!),
        ),
      );
    },
  );

  Widget _member(FolderMember member, FolderAccess access) {
    final now = DateTime.now();
    final level = folderSelection(member, now);
    final open = access.documents
        .where((file) => folderFileLevel(member, file).level != ShareLevel.none)
        .where((file) => folderFileLevel(member, file).level != ShareLevel.deny)
        .length;
    final inherited = member.inherited;
    return FileRow(
      key: ValueKey('folder-member-${member.userId}'),
      leading: AppSheetIconTile(icon: shareIcon(level)),
      title: member.name,
      subtitleLines: 7,
      subtitle: [
        joinFacts([
          member.position,
          if (member.source == AccessSource.folder) 'добавлен в папку',
        ]),
        if (member.partner)
          'Партнёр · видит всё'
        else if (member.rule == null && inherited != null)
          'Унаследовано от «${inherited.folderName}»'
        else
          level.hint,
        termsLabel(member.rule?.terms ?? const RuleTerms()),
        if (access.documents.isNotEmpty && !member.partner)
          'Доступно файлов: $open из ${access.documents.length}',
      ].where((line) => line.isNotEmpty).join('\n'),
      tags: [
        AppTag(
          label: level.label,
          color: shareColor(level),
          icon: shareIcon(level),
        ),
      ],
      onTap: member.partner ? null : () => _change(member),
      trailing: access.documents.isEmpty || member.partner
          ? null
          : RowButton(
              icon: Icons.description_outlined,
              tooltip: 'Файлы: ${member.name}',
              onPressed: () => _files(member),
            ),
    );
  }
}
