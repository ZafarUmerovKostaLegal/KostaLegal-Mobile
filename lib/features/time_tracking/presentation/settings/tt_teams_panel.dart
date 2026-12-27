import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/platform/app_platform.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';

import '../../domain/entities/tt_catalog.dart';
import '../../domain/repositories/tt_settings_repository.dart';
import '../../time_tracking_composition.dart';
import 'settings_widgets.dart';

class TtTeamsPanel extends StatefulWidget {
  const TtTeamsPanel({super.key, required this.canManage, this.repository});

  final bool canManage;
  final TtSettingsRepository? repository;

  @override
  State<TtTeamsPanel> createState() => _TtTeamsPanelState();
}

class _TtTeamsPanelState extends State<TtTeamsPanel> {
  late final _repo =
      widget.repository ?? TimeTrackingRouteDependencies.of(context).settings;

  List<TtTeam> _teams = const [];
  List<TtOrgUser> _users = const [];
  bool _includeArchived = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _repo.listTeams(includeArchived: _includeArchived),
        _repo.listOrgUsers(),
      ]);
      if (!mounted) return;
      setState(() {
        _teams = results[0] as List<TtTeam>;
        _users = results[1] as List<TtOrgUser>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  String _userLabel(int id) {
    for (final u in _users) {
      if (u.authUserId == id) return u.label;
    }
    return 'Пользователь $id';
  }

  Future<void> _openEditor({TtTeam? existing}) async {
    final partners = _users.where((u) => u.isPartner).toList();
    if (widget.canManage && partners.isEmpty && existing == null) {
      ttSnack(context, 'Нет пользователей с ролью партнёра');
      return;
    }
    final saved = await showAppSheet<bool>(
      context: context,
      expand: true,
      builder: (ctx) => _TeamEditorSheet(
        canManage: widget.canManage,
        users: _users,
        partners: partners.isEmpty ? _users : partners,
        existing: existing,
        onSave: (name, partnerId, memberIds, archived) async {
          if (existing == null) {
            await _repo.createTeam(
              CreateTtTeamInput(
                name: name,
                partnerAuthUserId: partnerId,
                memberAuthUserIds: memberIds,
              ),
            );
          } else {
            await _repo.patchTeam(
              existing.id,
              PatchTtTeamInput(
                name: name,
                partnerAuthUserId: partnerId,
                memberAuthUserIds: memberIds,
                isArchived: archived,
              ),
            );
          }
        },
        onDelete: existing == null ? null : () => _repo.deleteTeam(existing.id),
      ),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Text(
          'Команды',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Команды для отчётов и распределения нагрузки.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 12),
        TtSettingsCard(
          child: Column(
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Показать архивные'),
                value: _includeArchived,
                onChanged: (v) async {
                  setState(() => _includeArchived = v);
                  await _load();
                },
              ),
              if (widget.canManage)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const AppIcon(Icons.add_rounded),
                    label: const Text('Новая команда'),
                  ),
                ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: AppSpinner()),
          )
        else if (_teams.isEmpty)
          ttEmptyState('Нет команд')
        else
          ..._teams.map((team) {
            final members = team.memberAuthUserIds
                .map(_userLabel)
                .take(4)
                .join(', ');
            final more = team.memberAuthUserIds.length > 4
                ? ' +${team.memberAuthUserIds.length - 4}'
                : '';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TtListTileCard(
                title: team.name,
                subtitle: [
                  'Партнёр: ${team.partnerDisplayName ?? _userLabel(team.partnerAuthUserId)}',
                  if (members.isNotEmpty) 'Участники: $members$more',
                  if (team.isArchived) 'архив',
                ].join('\n'),
                onTap: widget.canManage
                    ? () => _openEditor(existing: team)
                    : null,
                trailing: widget.canManage
                    ? IconButton(
                        icon: const AppIcon(Icons.edit_outlined, size: 20),
                        onPressed: () => _openEditor(existing: team),
                      )
                    : null,
              ),
            );
          }),
      ],
    );
  }
}

class _TeamEditorSheet extends StatefulWidget {
  const _TeamEditorSheet({
    required this.canManage,
    required this.users,
    required this.partners,
    required this.onSave,
    this.existing,
    this.onDelete,
  });

  final bool canManage;
  final List<TtOrgUser> users;
  final List<TtOrgUser> partners;
  final TtTeam? existing;
  final Future<void> Function(
    String name,
    int partnerId,
    List<int> memberIds,
    bool? isArchived,
  )
  onSave;
  final Future<void> Function()? onDelete;

  @override
  State<_TeamEditorSheet> createState() => _TeamEditorSheetState();
}

class _TeamEditorSheetState extends State<_TeamEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _search;
  late int? _partnerId;
  late Set<int> _members;
  late bool _archived;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _search = TextEditingController();
    _partnerId =
        e?.partnerAuthUserId ??
        (widget.partners.isNotEmpty ? widget.partners.first.authUserId : null);
    _members = {...?e?.memberAuthUserIds};
    _archived = e?.isArchived ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final partnerId = _partnerId;
    if (name.isEmpty) {
      ttSnack(context, 'Укажите название');
      return;
    }
    if (partnerId == null) {
      ttSnack(context, 'Выберите партнёра');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.onSave(
        name,
        partnerId,
        _members.toList(),
        widget.existing == null ? null : _archived,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ttSnack(context, '$e');
      }
    }
  }

  Future<void> _delete() async {
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.delete_outline_rounded,
      caption: 'Настройки',
      title: 'Удалить команду?',
      message: 'Действие нельзя отменить.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (!ok || widget.onDelete == null) return;
    setState(() => _busy = true);
    try {
      await widget.onDelete!();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ttSnack(context, '$e');
      }
    }
  }

  Future<void> _pickPartner() async {
    if (!widget.canManage || _busy) return;
    final id = await showAppActionSheet<int>(
      context: context,
      title: 'Партнёр',
      caption: 'Команда',
      actions: [
        for (final user in widget.partners)
          AppSheetActionItem(
            value: user.authUserId,
            icon: Icons.person_outline_rounded,
            label: user.label,
            selected: user.authUserId == _partnerId,
          ),
      ],
    );
    if (id != null && mounted) setState(() => _partnerId = id);
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final filtered = widget.users.where((u) {
      if (q.isEmpty) return true;
      return u.label.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q);
    }).toList();

    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.groups_outlined,
        caption: 'Команда',
        title: widget.existing == null
            ? 'Новая команда'
            : 'Редактировать команду',
        subtitle: 'Участников: ${_members.length}',
        onClose: () => Navigator.of(context).maybePop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            enabled: widget.canManage && !_busy,
            decoration: const InputDecoration(
              labelText: 'Название *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          if (AppPlatform.isCupertino)
            AppPickerField(
              value: widget.partners
                  .where((u) => u.authUserId == _partnerId)
                  .firstOrNull
                  ?.label,
              placeholder: 'Партнёр *',
              onTap: _pickPartner,
            )
          else
            DropdownButtonFormField<int>(
              initialValue: _partnerId,
              decoration: const InputDecoration(
                labelText: 'Партнёр *',
                border: OutlineInputBorder(),
              ),
              items: widget.partners
                  .map(
                    (u) => DropdownMenuItem(
                      value: u.authUserId,
                      child: Text(u.label, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: widget.canManage && !_busy
                  ? (v) => setState(() => _partnerId = v)
                  : null,
            ),
          if (widget.existing != null)
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('В архиве'),
              value: _archived,
              onChanged: widget.canManage && !_busy
                  ? (v) => setState(() => _archived = v)
                  : null,
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Поиск участников',
              prefixIcon: AppIcon(Icons.search_rounded),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          for (final u in filtered)
            Builder(
              builder: (_) {
                final checked = _members.contains(u.authUserId);
                return CheckboxListTile.adaptive(
                  value: checked,
                  title: Text(u.label),
                  subtitle: Text(u.email, style: const TextStyle(fontSize: 12)),
                  onChanged: widget.canManage && !_busy
                      ? (v) {
                          setState(() {
                            if (v == true) {
                              _members.add(u.authUserId);
                            } else {
                              _members.remove(u.authUserId);
                            }
                          });
                        }
                      : null,
                );
              },
            ),
        ],
      ),
      footer: AppSheetEditorFooter(
        canSave: widget.canManage,
        busy: _busy,
        onSave: _save,
        onDelete: widget.onDelete == null ? null : _delete,
      ),
    );
  }
}
