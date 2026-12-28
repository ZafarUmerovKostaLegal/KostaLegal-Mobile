import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_admin_logic.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_models.dart';
import '../bloc/audit_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';

Color auditColor(AuditGroup group) => switch (group) {
  AuditGroup.files => filesGreen,
  AuditGroup.views => filesBlue,
  AuditGroup.edits => filesAmber,
  AuditGroup.removals || AuditGroup.denied => filesRed,
  AuditGroup.access => const Color(0xFF7C3AED),
  AuditGroup.all => filesGray,
};

IconData auditIcon(AuditGroup group) => switch (group) {
  AuditGroup.files => Icons.upload_file_rounded,
  AuditGroup.views => Icons.visibility_outlined,
  AuditGroup.edits => Icons.edit_outlined,
  AuditGroup.removals => Icons.delete_outline_rounded,
  AuditGroup.access => Icons.lock_person_outlined,
  AuditGroup.denied => Icons.block_rounded,
  AuditGroup.all => Icons.history_rounded,
};

class AuditRow extends StatelessWidget {
  const AuditRow({
    super.key,
    required this.event,
    this.matter = true,
    this.onPerson,
  });

  final AuditEvent event;
  final bool matter;
  final VoidCallback? onPerson;

  @override
  Widget build(BuildContext context) {
    final group = AuditGroup.of(event.action);
    return FileRow(
      leading: AppSheetIconTile(icon: auditIcon(group)),
      title: event.targetName.isEmpty
          ? auditLabel(event.action)
          : event.targetName,
      subtitleLines: 6,
      subtitle: [
        joinFacts([
          event.userName,
          if (event.at case final at?)
            DateFormat(
              onPerson == null && !matter ? 'd MMM, HH:mm' : 'HH:mm',
              'ru',
            ).format(at),
        ]),
        if (matter) event.matterName,
        event.detail,
      ].where((line) => line.isNotEmpty).join('\n'),
      tags: [AppTag(label: auditLabel(event.action), color: auditColor(group))],
      onTap: onPerson,
    );
  }
}

class AuditLogPage extends StatefulWidget {
  const AuditLogPage({super.key, required this.env, required this.directory});

  final FilesEnv env;
  final FilesDirectory directory;

  @override
  State<AuditLogPage> createState() => _AuditLogPageState();
}

class _AuditLogPageState extends State<AuditLogPage> {
  late final _cubit = AuditCubit(repository: widget.env.admin)..load();
  final _search = TextEditingController();
  final _closed = <DateTime?>{};
  AuditGroup _group = AuditGroup.all;
  String? _action;
  FilePerson? _person;
  FilesMatter? _matter;
  Timer? _typing;

  @override
  void dispose() {
    _typing?.cancel();
    _cubit.close();
    _search.dispose();
    super.dispose();
  }

  void _apply() {
    _typing?.cancel();
    _cubit.filter((
      query: _search.text.trim(),
      actions: _action == null ? _group.actions : {_action!},
      userId: _person?.id,
      matterId: _matter?.id,
    ));
  }

  void _reset() {
    setState(() {
      _search.clear();
      _group = AuditGroup.all;
      _action = null;
      _person = null;
      _matter = null;
    });
    _apply();
  }

  Future<void> _filters() async {
    final picked = await showAppActionSheet<String>(
      context: context,
      title: 'Фильтры',
      icon: Icons.tune_rounded,
      actions: [
        AppSheetActionItem(
          value: 'matter',
          icon: Icons.work_outline_rounded,
          label: _matter?.name ?? 'Любое дело',
          selected: _matter != null,
        ),
        AppSheetActionItem(
          value: 'action',
          icon: Icons.tune_rounded,
          label: _action == null ? 'Все действия' : auditLabel(_action!),
          selected: _action != null,
        ),
        AppSheetActionItem(
          value: 'person',
          icon: Icons.person_outline_rounded,
          label: _person?.name ?? 'Все сотрудники',
          selected: _person != null,
        ),
        const AppSheetActionItem(
          value: 'reset',
          icon: Icons.filter_alt_off_outlined,
          label: 'Сбросить фильтры',
          separated: true,
        ),
      ],
    );
    if (!mounted) return;
    switch (picked) {
      case 'matter':
        final matter = await pickMatter(context, [
          for (final client in widget.directory.clients) ...client.matters,
        ]);
        if (matter == null || !mounted) return;
        setState(() => _matter = matter);
      case 'action':
        final action = await showAppActionSheet<String>(
          context: context,
          title: 'Действие',
          icon: Icons.tune_rounded,
          actions: [
            const AppSheetActionItem(
              value: '',
              icon: Icons.apps_rounded,
              label: 'Все действия',
            ),
            for (final MapEntry(:key, :value) in auditActions.entries)
              AppSheetActionItem(
                value: key,
                icon: auditIcon(AuditGroup.of(key)),
                label: value,
                selected: key == _action,
              ),
          ],
        );
        if (action == null || !mounted) return;
        setState(() {
          _action = action.isEmpty ? null : action;
          _group = AuditGroup.all;
        });
      case 'person':
        final person = await pickStaff(context, widget.env.access);
        if (person == null || !mounted) return;
        setState(() => _person = (id: person.id, name: person.name));
      case 'reset':
        return _reset();
      default:
        return;
    }
    _apply();
  }

  Future<void> _export() async {
    final day = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await saveFile(context, widget.env.device, (
      name: 'file-manager-audit-$day.csv',
      bytes: utf8.encode(auditCsv(_cubit.state.items)),
    ));
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<AuditCubit, AuditState>(
    bloc: _cubit,
    builder: (context, state) => FilesScaffold(
      title: 'Журнал аудита',
      child: Builder(builder: (context) => _body(context, state)),
    ),
  );

  Widget _body(BuildContext context, AuditState state) {
    final now = DateTime.now();
    final filters = [_action, _person, _matter].nonNulls.length;
    final rows = <Object>[
      for (final day in auditDays(state.items)) ...[
        day,
        if (!_closed.contains(day.day)) ...day.events,
      ],
      if (state.hasMore) 'more',
    ];
    return Column(
      children: [
        const SizedBox(height: 10),
        PageGutter(
          child: Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: _search,
                  hint: 'Документ, сотрудник или дело…',
                  onChanged: (_) {
                    _typing?.cancel();
                    _typing = Timer(const Duration(milliseconds: 350), _apply);
                  },
                ),
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.tune_rounded,
                tooltip: 'Фильтры',
                badge: filters,
                onPressed: _filters,
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.download_rounded,
                tooltip: 'Экспорт CSV',
                onPressed: () {
                  if (state.items.isNotEmpty) _export();
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ChoiceStrip(
          gutter: true,
          values: AuditGroup.values,
          selected: _group,
          label: (group) => group.label,
          onSelected: (group) {
            setState(() {
              _group = group;
              _action = null;
            });
            _apply();
          },
        ),
        Expanded(
          child: FilesList(
            loading: state.loading,
            error: state.error,
            onRefresh: _cubit.load,
            count: rows.length,
            header: [
              if (_person case final person?)
                Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    label: Text(person.name),
                    deleteButtonTooltipMessage: 'Показать всех сотрудников',
                    onDeleted: () {
                      setState(() => _person = null);
                      _apply();
                    },
                  ),
                ),
              if (state.items.isNotEmpty)
                AppHint('Всего событий: ${state.total}'),
            ],
            empty: AppEmptyState(
              icon: Icons.history_rounded,
              title: 'По этим фильтрам событий нет',
              action: TextButton(
                onPressed: _reset,
                child: const Text('Сбросить фильтры'),
              ),
            ),
            builder: (context, index) => switch (rows[index]) {
              final AuditEvent event => AuditRow(
                key: ValueKey('audit-${event.id}'),
                event: event,
                onPerson: event.userId <= 0 || _person?.id == event.userId
                    ? null
                    : () {
                        setState(
                          () => _person = (
                            id: event.userId,
                            name: event.userName,
                          ),
                        );
                        _apply();
                      },
              ),
              ({DateTime? day, List<AuditEvent> events}) day => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  day.day == null ? 'Без даты' : dayTitle(day.day!, now),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                trailing: AppHint('событий: ${day.events.length}'),
                onTap: () => setState(() {
                  if (!_closed.remove(day.day)) _closed.add(day.day);
                }),
              ),
              _ => Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: OutlinedButton(
                  onPressed: state.loadingMore ? null : _cubit.more,
                  child: Text(
                    state.loadingMore
                        ? 'Загружаем…'
                        : 'Показать ещё '
                              '${(state.total - state.items.length).clamp(0, auditPageSize)}'
                              ' из ${state.total}',
                  ),
                ),
              ),
            },
          ),
        ),
      ],
    );
  }
}
