import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_catalog.dart';
import '../../domain/repositories/tt_settings_repository.dart';
import '../../time_tracking_composition.dart';
import 'settings_widgets.dart';

class TtTasksPanel extends StatefulWidget {
  const TtTasksPanel({super.key, required this.canManage, this.repository});

  final bool canManage;
  final TtSettingsRepository? repository;

  @override
  State<TtTasksPanel> createState() => _TtTasksPanelState();
}

class _TtTasksPanelState extends State<TtTasksPanel> {
  late final _repo =
      widget.repository ?? TimeTrackingRouteDependencies.of(context).settings;

  List<TtClient> _clients = const [];
  List<TtProject> _projects = const [];
  List<TtTask> _tasks = const [];
  TtClient? _client;
  TtProject? _project;
  bool _loadingClients = true;
  bool _loadingProjects = false;
  bool _loadingTasks = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadClients();
  }

  Future<void> _loadClients() async {
    setState(() {
      _loadingClients = true;
      _error = null;
    });
    try {
      final clients = await _repo.listClients();
      if (!mounted) return;
      setState(() {
        _clients = clients;
        _loadingClients = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingClients = false;
        _error = '$e';
      });
    }
  }

  Future<void> _selectClient(TtClient client) async {
    setState(() {
      _client = client;
      _project = null;
      _projects = const [];
      _tasks = const [];
      _loadingProjects = true;
    });
    try {
      final projects = await _repo.listProjects(client.id);
      if (!mounted) return;
      setState(() {
        _projects = projects;
        _loadingProjects = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingProjects = false;
        _error = '$e';
      });
    }
  }

  Future<void> _selectProject(TtProject project) async {
    final client = _client;
    if (client == null) return;
    setState(() {
      _project = project;
      _loadingTasks = true;
      _tasks = const [];
    });
    try {
      final tasks = await _repo.listTasks(client.id, project.id);
      if (!mounted) return;
      setState(() {
        _tasks = tasks;
        _loadingTasks = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingTasks = false;
        _error = '$e';
      });
    }
  }

  Future<void> _reloadTasks() async {
    final client = _client;
    final project = _project;
    if (client == null || project == null) return;
    setState(() => _loadingTasks = true);
    try {
      final tasks = await _repo.listTasks(client.id, project.id);
      if (!mounted) return;
      setState(() {
        _tasks = tasks;
        _loadingTasks = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingTasks = false;
        _error = '$e';
      });
    }
  }

  Future<void> _openTaskEditor({TtTask? existing}) async {
    final client = _client;
    final project = _project;
    if (client == null || project == null) return;
    final saved = await showAppSheet<bool>(
      context: context,
      builder: (ctx) => _TaskEditorSheet(
        canManage: widget.canManage,
        existing: existing,
        onSave: (input) async {
          if (existing == null) {
            await _repo.createTask(client.id, project.id, input);
          } else {
            await _repo.patchTask(
              client.id,
              project.id,
              existing.id,
              PatchTtTaskInput(
                name: input.name,
                defaultBillableRate: input.defaultBillableRate,
                billableByDefault: input.billableByDefault,
                billingMode: input.billingMode,
                flatFeeAmount: input.flatFeeAmount,
                flatFeeCurrency: input.flatFeeCurrency,
              ),
            );
          }
        },
        onDelete: existing == null
            ? null
            : () async {
                await _repo.deleteTask(client.id, project.id, existing.id);
              },
      ),
    );
    if (saved == true) await _reloadTasks();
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
          'Задачи по проектам',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Выберите клиента и проект, затем управляйте задачами.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 12),
        if (!widget.canManage)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TtSettingsCard(
              child: Text(
                'Только просмотр. Редактирование доступно администраторам и партнёрам.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        TtSettingsCard(
          child: Column(
            children: [
              _PickerButton(
                label: 'Клиент',
                value: _client?.name,
                loading: _loadingClients,
                onTap: _clients.isEmpty
                    ? null
                    : () async {
                        final picked = await showTtPicker<TtClient>(
                          context: context,
                          title: 'Клиент',
                          items: _clients,
                          labelOf: (c) => c.name,
                          selected: _client,
                        );
                        if (picked != null) await _selectClient(picked);
                      },
              ),
              const SizedBox(height: 10),
              _PickerButton(
                label: 'Проект',
                value: _project?.label,
                loading: _loadingProjects,
                onTap: _client == null || _projects.isEmpty
                    ? null
                    : () async {
                        final picked = await showTtPicker<TtProject>(
                          context: context,
                          title: 'Проект',
                          items: _projects,
                          labelOf: (p) => p.label,
                          selected: _project,
                        );
                        if (picked != null) await _selectProject(picked);
                      },
              ),
              if (widget.canManage) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _project == null
                        ? null
                        : () => _openTaskEditor(),
                    icon: const AppIcon(Icons.add_rounded),
                    label: const Text('Новая задача'),
                  ),
                ),
              ],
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
        if (_project == null)
          ttEmptyState('Выберите клиента и проект')
        else if (_loadingTasks)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: AppSpinner()),
          )
        else if (_tasks.isEmpty)
          ttEmptyState('Нет задач')
        else
          ..._tasks.map(
            (task) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TtListTileCard(
                title: task.name,
                subtitle: [
                  if (task.isFlatFee)
                    'Фикс: ${task.flatFeeAmount ?? '—'} ${task.flatFeeCurrency ?? 'UZS'}'
                  else if (task.defaultBillableRate != null)
                    'Ставка: ${task.defaultBillableRate}'
                  else
                    'Почасовая',
                  if (task.billableByDefault) 'биллируемая',
                ].join(' · '),
                onTap: widget.canManage
                    ? () => _openTaskEditor(existing: task)
                    : null,
                trailing: widget.canManage
                    ? IconButton(
                        icon: const AppIcon(Icons.edit_outlined, size: 20),
                        onPressed: () => _openTaskEditor(existing: task),
                      )
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

class _PickerButton extends StatelessWidget {
  const _PickerButton({
    required this.label,
    required this.value,
    required this.onTap,
    this.loading = false,
  });

  final String label;
  final String? value;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: loading ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          suffixIcon: loading
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: AppSpinner(strokeWidth: 2),
                  ),
                )
              : const AppIcon(Icons.expand_more_rounded),
        ),
        child: Text(
          value ?? 'Не выбран',
          style: TextStyle(
            color: value == null ? scheme.onSurfaceVariant : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _TaskEditorSheet extends StatefulWidget {
  const _TaskEditorSheet({
    required this.canManage,
    required this.onSave,
    this.existing,
    this.onDelete,
  });

  final bool canManage;
  final TtTask? existing;
  final Future<void> Function(CreateTtTaskInput input) onSave;
  final Future<void> Function()? onDelete;

  @override
  State<_TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<_TaskEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _rate;
  late final TextEditingController _flat;
  late final TextEditingController _currency;
  late bool _billable;
  late bool _flatFee;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _rate = TextEditingController(
      text: e?.defaultBillableRate?.toString() ?? '',
    );
    _flat = TextEditingController(
      text: e?.flatFeeAmount?.toString() ?? '230000',
    );
    _currency = TextEditingController(text: e?.flatFeeCurrency ?? 'UZS');
    _billable = e?.billableByDefault ?? true;
    _flatFee = e?.isFlatFee ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _flat.dispose();
    _currency.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ttSnack(context, 'Укажите название');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.onSave(
        CreateTtTaskInput(
          name: name,
          billableByDefault: _billable,
          billingMode: _flatFee ? 'flat_fee' : 'hourly',
          defaultBillableRate: _flatFee
              ? null
              : num.tryParse(_rate.text.trim()),
          flatFeeAmount: _flatFee ? num.tryParse(_flat.text.trim()) : null,
          flatFeeCurrency: _flatFee ? _currency.text.trim() : null,
        ),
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
      title: 'Удалить задачу?',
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

  @override
  Widget build(BuildContext context) {
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.task_alt_rounded,
        caption: 'Задача',
        title: widget.existing == null
            ? 'Новая задача'
            : 'Редактировать задачу',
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
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Биллируемая по умолчанию'),
            value: _billable,
            onChanged: widget.canManage && !_busy
                ? (v) => setState(() => _billable = v)
                : null,
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Фиксированная оплата'),
            value: _flatFee,
            onChanged: widget.canManage && !_busy
                ? (v) => setState(() => _flatFee = v)
                : null,
          ),
          if (_flatFee) ...[
            TextField(
              controller: _flat,
              enabled: widget.canManage && !_busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Сумма *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _currency,
              enabled: widget.canManage && !_busy,
              decoration: const InputDecoration(
                labelText: 'Валюта',
                border: OutlineInputBorder(),
              ),
            ),
          ] else
            TextField(
              controller: _rate,
              enabled: widget.canManage && !_busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Ставка (опционально)',
                border: OutlineInputBorder(),
              ),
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
