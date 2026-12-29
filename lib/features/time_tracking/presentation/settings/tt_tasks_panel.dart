import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_catalog.dart';
import '../../domain/repositories/tt_settings_repository.dart';
import '../../time_tracking_composition.dart';
import '../tt_report_ui.dart';
import '../widgets/tt_client_form.dart';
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
        _error = userErrorText(e);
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
      _error = null;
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
        _error = userErrorText(e);
      });
    }
  }

  Future<void> _selectProject(TtProject project) async {
    final client = _client;
    if (client == null) return;
    setState(() {
      _project = project;
      _loadingTasks = true;
      _error = null;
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
        _error = userErrorText(e);
      });
    }
  }

  Future<void> _reloadTasks() async {
    final client = _client;
    final project = _project;
    if (client == null || project == null) return;
    setState(() {
      _loadingTasks = true;
      _error = null;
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
        _error = userErrorText(e);
      });
    }
  }

  Future<void> _retry() async {
    final client = _client;
    if (client == null) return _loadClients();
    if (_project == null) return _selectClient(client);
    return _reloadTasks();
  }

  Future<void> _pickClient() async {
    final picked = await showTtPicker<TtClient>(
      context: context,
      title: 'Клиент',
      icon: Icons.business_outlined,
      items: _clients,
      labelOf: (client) => client.name,
      selected: _client,
    );
    if (picked != null && mounted) await _selectClient(picked);
  }

  Future<void> _pickProject() async {
    final picked = await showTtPicker<TtProject>(
      context: context,
      title: 'Проект',
      icon: Icons.folder_outlined,
      items: _projects,
      labelOf: (project) => project.label,
      selected: _project,
    );
    if (picked != null && mounted) await _selectProject(picked);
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
        if (!widget.canManage)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: AppHint(
              'Только просмотр. Редактирование доступно администраторам и '
              'партнёрам.',
            ),
          ),
        AppPickerField(
          height: 44,
          leading: Icons.business_outlined,
          value: _client?.name,
          placeholder: 'Выберите клиента',
          busy: _loadingClients,
          onTap: _clients.isEmpty ? null : _pickClient,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: AppPickerField(
                height: 44,
                leading: Icons.folder_outlined,
                value: _project?.label,
                placeholder:
                    _client != null && !_loadingProjects && _projects.isEmpty
                    ? 'Проектов нет'
                    : 'Выберите проект',
                busy: _loadingProjects,
                onTap: _projects.isEmpty ? null : _pickProject,
              ),
            ),
            if (widget.canManage) ...[
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.add_rounded,
                tooltip: 'Новая задача',
                filled: true,
                onPressed: _project == null ? null : () => _openTaskEditor(),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (_error case final error?)
          AppErrorBanner(error, onRetry: _retry)
        else if (_project == null)
          const AppEmptyState(
            icon: Icons.task_alt_rounded,
            title: 'Задачи проекта',
            text: 'Появятся здесь после выбора клиента и проекта',
          )
        else if (_loadingTasks)
          const TtLoadingBlock()
        else if (_tasks.isEmpty)
          const AppEmptyState(
            icon: Icons.task_alt_rounded,
            title: 'Задач пока нет',
          )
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
                        tooltip: 'Изменить',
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
  late String _currency;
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
    _currency = e?.flatFeeCurrency ?? 'UZS';
    _billable = e?.billableByDefault ?? true;
    _flatFee = e?.isFlatFee ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _flat.dispose();
    super.dispose();
  }

  Future<void> _pickCurrency() async {
    final picked = await pickCurrency(context, _currency);
    if (picked != null && mounted) setState(() => _currency = picked);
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
          flatFeeCurrency: _flatFee ? _currency : null,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ttSnack(context, userErrorText(e));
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
        ttSnack(context, userErrorText(e));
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
          AppLabeledField(
            label: 'Название',
            required: true,
            child: AppTextField(controller: _name, hint: 'Название'),
          ),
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
            AppLabeledField(
              label: 'Сумма',
              required: true,
              child: AppTextField(
                controller: _flat,
                hint: '0',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
              ),
            ),
            AppLabeledField(
              label: 'Валюта',
              child: AppPickerField(
                value: _currency,
                placeholder: 'Валюта',
                onTap: _pickCurrency,
              ),
            ),
          ] else
            AppLabeledField(
              label: 'Ставка',
              child: AppTextField(
                controller: _rate,
                hint: 'Необязательно',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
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
