import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';

const _levels = [
  FileLevel.read,
  FileLevel.edit,
  FileLevel.manage,
  FileLevel.deny,
];

class DiskAccessSheet extends StatefulWidget {
  const DiskAccessSheet({
    super.key,
    required this.repository,
    required this.folderId,
    required this.name,
  });

  final DiskRepository repository;
  final String? folderId;
  final String name;

  @override
  State<DiskAccessSheet> createState() => _DiskAccessSheetState();
}

class _DiskAccessSheetState extends State<DiskAccessSheet> {
  late final _cubit = FilesLoadCubit<List<DiskGrant>>(
    () => widget.repository.grants(widget.folderId),
  )..load();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await _cubit.run(action);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _add(List<DiskGrant> grants) async {
    if (_busy) return;
    setState(() => _busy = true);
    List<FilePerson>? people;
    String? error;
    try {
      people = await widget.repository.colleagues();
    } catch (e) {
      error = userErrorText(e);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (people == null) return;
    final known = {for (final grant in grants) grant.userId};
    final rest = [
      for (final person in people)
        if (!known.contains(person.id)) person,
    ]..sort((a, b) => compareFileNames(a.name, b.name));
    final person = await showAppSearchSheet<FilePerson>(
      context: context,
      title: 'Сотрудник',
      icon: Icons.person_add_alt_1_outlined,
      searchHint: 'Имя сотрудника',
      emptyText: 'Никого не нашли',
      search: (query) => [
        for (final person in rest)
          if (query.trim().isEmpty || fileMatches(person.name, query.trim()))
            person,
      ],
      itemBuilder: (context, person, onTap) => ListTile(
        key: ValueKey('file-person-${person.id}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        title: Text(person.name),
        onTap: onTap,
      ),
    );
    if (person == null || !mounted) return;
    await _level((
      userId: person.id,
      userName: person.name,
      level: .none,
      note: '',
    ));
  }

  Future<void> _level(DiskGrant grant) async {
    final level = await pickFileLevel(
      context,
      title: grant.userName,
      levels: _levels,
      selected: grant.level,
    );
    if (level == null || level == grant.level || !mounted) return;
    await _run(
      () => widget.repository.grant(widget.folderId, (
        userId: grant.userId,
        userName: grant.userName,
        level: level,
        note: grant.note,
      )),
    );
  }

  Future<void> _remove(DiskGrant grant) async {
    final sure = await showAppConfirmSheet(
      context: context,
      title: 'Убрать правило?',
      message:
          '${grant.userName}: останется обычный доступ, без отдельного правила '
          'для этой папки.',
      confirmLabel: 'Убрать',
      danger: true,
    );
    if (sure && mounted) {
      await _run(() => widget.repository.revoke(widget.folderId, grant.userId));
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<
        FilesLoadCubit<List<DiskGrant>>,
        FilesLoadState<List<DiskGrant>>
      >(
        bloc: _cubit,
        builder: (context, state) {
          final grants = state.data;
          return AppSheetLayout(
            header: AppSheetHeader(
              icon: Icons.lock_person_outlined,
              title: 'Доступ к папке',
              subtitle: widget.name,
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppHint(
                  'Кто может просматривать, редактировать или управлять этой '
                  'папкой.',
                ),
                const SizedBox(height: 8),
                if (_error ?? state.error case final error?)
                  AppErrorBanner(
                    error,
                    onRetry: _error == null ? _cubit.load : null,
                  ),
                if (grants == null && state.loading)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: AppSpinner()),
                  )
                else if (grants != null && grants.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: AppHint('Пока никому не выдан отдельный доступ'),
                    ),
                  ),
                for (final grant in grants ?? const <DiskGrant>[])
                  FileRow(
                    leading: AppSheetIconTile(
                      icon: grant.level == FileLevel.deny
                          ? Icons.block_rounded
                          : Icons.person_outline_rounded,
                    ),
                    title: grant.userName,
                    subtitle: joinFacts([grant.level.label, grant.note]),
                    onTap: () => _level(grant),
                    trailing: RowButton(
                      icon: Icons.close_rounded,
                      tooltip: 'Убрать: ${grant.userName}',
                      onPressed: () => _remove(grant),
                    ),
                  ),
              ],
            ),
            footer: AppSheetFooterButtons(
              primaryLabel: 'Добавить сотрудника',
              busy: _busy,
              onPrimary: grants == null ? null : () => _add(grants),
              secondaryLabel: 'Закрыть',
            ),
          );
        },
      );
}
