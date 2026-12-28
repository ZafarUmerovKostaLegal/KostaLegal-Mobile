import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_access_logic.dart';
import '../../domain/file_admin_models.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';
import 'rule_sheet.dart';

typedef _Cubit = FilesLoadCubit<DocumentAccess>;
typedef _State = FilesLoadState<DocumentAccess>;

class DocumentAccessPage extends StatefulWidget {
  const DocumentAccessPage({
    super.key,
    required this.env,
    required this.documentId,
    required this.title,
  });

  final FilesEnv env;
  final String documentId;
  final String title;

  @override
  State<DocumentAccessPage> createState() => _DocumentAccessPageState();
}

class _DocumentAccessPageState extends State<DocumentAccessPage> {
  late final _cubit = _Cubit(
    () => widget.env.access.document(widget.documentId),
  )..load();

  AccessScope get _scope =>
      (target: AccessTarget.document, id: widget.documentId);

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _change(
    int userId,
    String name, {
    ShareRule? rule,
    bool added = false,
  }) async {
    final choice = await showRuleSheet<ShareLevel>(
      context,
      title: name,
      subtitle: widget.title,
      options: shareOptions(fileRuleLevels, file: true),
      selected: rule?.level ?? (added ? ShareLevel.read : null),
      terms: rule?.terms ?? const RuleTerms(),
      resetLabel: rule == null ? null : 'Убрать правило — как в папке',
      notice: added
          ? 'Человек увидит только этот файл, даже если у него нет доступа к '
                'папке или делу.'
          : '',
    );
    if (choice == null || !mounted) return;
    final level = choice.level;
    await filesAct(
      context,
      _cubit.run(
        () => level == null
            ? widget.env.access.dropRule(_scope, userId)
            : widget.env.access.putRule(
                _scope,
                RuleInput(
                  userId: userId,
                  userName: name,
                  level: level.name,
                  terms: choice.terms,
                ),
              ),
      ),
      'Доступ обновлён',
    );
  }

  Future<void> _add(DocumentAccess access) async {
    final person = await pickStaff(
      context,
      widget.env.access,
      title: 'Открыть файл сотруднику',
      without: {for (final member in access.members) member.userId},
    );
    if (person != null && mounted) {
      await _change(person.id, person.name, added: true);
    }
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<_Cubit, _State>(
    bloc: _cubit,
    builder: (context, state) {
      final access = state.data;
      final members = access?.members ?? const <DocumentMember>[];
      return FilesScaffold(
        title: 'Доступ к файлу',
        actions: [
          IconButton(
            tooltip: 'Открыть файл сотруднику',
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
            Text(
              widget.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            if (access != null) ...[
              const SizedBox(height: 4),
              AppHint(
                'Загрузил: ${access.createdBy} · Папка: '
                '${access.folderName.isEmpty ? 'корень дела' : access.folderName}',
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: access.restricted,
                title: const Text('Конфиденциальный файл'),
                subtitle: AppHint(
                  access.restricted
                      ? 'Права папки на файл не действуют: его видят автор, '
                            'партнёры и только отмеченные ниже.'
                      : 'Файл открыт всем, у кого есть доступ к папке. '
                            'Отдельные правила ниже главнее прав папки.',
                ),
                onChanged: state.loading
                    ? null
                    : (on) => filesAct(
                        context,
                        _cubit.run(
                          () => widget.env.access.restrict(
                            widget.documentId,
                            on: on,
                          ),
                        ),
                        'Доступ обновлён',
                      ),
              ),
            ],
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

  Widget _member(DocumentMember member, DocumentAccess access) {
    final fixed = member.owner || member.partner;
    final level = member.owner
        ? ShareLevel.owner
        : member.partner
        ? ShareLevel.partner
        : member.effective;
    final via = member.viaFolder;
    final note = switch (level) {
      ShareLevel.owner => ShareLevel.owner.hint,
      ShareLevel.partner => 'Партнёр · видит всё',
      _ when via == ShareLevel.deny =>
        'Папка закрыта для сотрудника — файл тоже скрыт.',
      _ when member.rule != null => 'Отдельное правило для этого файла',
      _ when access.restricted =>
        'Права папки не действуют: файл '
            'конфиденциальный.',
      ShareLevel.read ||
      ShareLevel.edit => 'Доступ через папку «${access.folderName}».',
      _ => 'Файл не виден: нет доступа ни к файлу, ни к папке',
    };
    return FileRow(
      key: ValueKey('doc-member-${member.userId}'),
      leading: AppSheetIconTile(icon: shareIcon(level)),
      title: member.name,
      subtitleLines: 6,
      subtitle: [
        member.position,
        note,
        termsLabel(member.rule?.terms ?? const RuleTerms()),
      ].where((line) => line.isNotEmpty).join('\n'),
      tags: [
        AppTag(
          label: level == ShareLevel.own ? 'Не видит' : level.label,
          color: shareColor(level),
          icon: shareIcon(level),
        ),
      ],
      onTap: fixed
          ? null
          : () => _change(member.userId, member.name, rule: member.rule),
    );
  }
}
