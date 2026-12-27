import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/outlook_calendar_event.dart';
import '../../domain/entities/time_entry.dart';
import '../../domain/entities/timesheet_project_option.dart';
import '../../domain/entities/tt_catalog.dart';
import '../../domain/timesheet_dates.dart';
import '../../domain/timesheet_description.dart';
import '../../time_tracking_composition.dart';
import 'tt_searchable_select.dart';
import '../tt_palette.dart';

typedef TimesheetTaskLoader =
    Future<Either<Failure, List<TtTask>>> Function({
      required String clientId,
      required String projectId,
    });

class TimesheetEntryDraft {
  const TimesheetEntryDraft({
    required this.workDate,
    required this.durationSeconds,
    required this.isBillable,
    required this.taskName,
    required this.notes,
    this.entryId,
    this.projectId,
    this.projectName,
    this.taskId,
    this.startTimer = false,
  });

  final String? entryId;
  final String workDate;
  final int durationSeconds;
  final bool isBillable;
  final String taskName;
  final String notes;
  final String? projectId;
  final String? projectName;
  final String? taskId;
  final bool startTimer;

  bool get isEdit => entryId != null;
}

Future<TimesheetEntryDraft?> showTimesheetEntryEditor({
  required BuildContext context,
  required List<TimesheetProjectOption> projects,
  TimeEntry? initial,
  TimeEntry? cloneFrom,
  String? preferredTaskName,
  int? seedDurationSeconds,
  String? defaultWorkDate,
  TimesheetTaskLoader? loadTasks,
  bool timerAlreadyRunning = false,
}) {
  final seed = initial ?? cloneFrom;
  return showAppSheet<TimesheetEntryDraft>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => _TimesheetEntryEditorSheet(
      projects: projects
          .where((p) => !p.isClosed || (seed?.projectId == p.id))
          .toList(),
      initial: initial,
      cloneFrom: cloneFrom,
      preferredTaskName: preferredTaskName,
      seedDurationSeconds: seedDurationSeconds,
      defaultWorkDate: defaultWorkDate ?? TimesheetDates.ymd(DateTime.now()),
      timerAlreadyRunning: timerAlreadyRunning,
      loadTasks:
          loadTasks ??
          TimeTrackingRouteDependencies.of(context).tracking.listProjectTasks,
    ),
  );
}

class _TimesheetEntryEditorSheet extends StatefulWidget {
  const _TimesheetEntryEditorSheet({
    required this.projects,
    required this.defaultWorkDate,
    required this.loadTasks,
    required this.timerAlreadyRunning,
    this.initial,
    this.cloneFrom,
    this.preferredTaskName,
    this.seedDurationSeconds,
  });

  final List<TimesheetProjectOption> projects;
  final TimeEntry? initial;

  final TimeEntry? cloneFrom;
  final String? preferredTaskName;
  final int? seedDurationSeconds;
  final String defaultWorkDate;
  final TimesheetTaskLoader loadTasks;
  final bool timerAlreadyRunning;

  @override
  State<_TimesheetEntryEditorSheet> createState() =>
      _TimesheetEntryEditorSheetState();
}

class _TimesheetEntryEditorSheetState
    extends State<_TimesheetEntryEditorSheet> {
  late final TextEditingController _durationCtrl;
  late final TextEditingController _notesCtrl;
  late final FocusNode _notesFocus;
  final TtSearchableSelectController _taskSelectController =
      TtSearchableSelectController();
  late final int _initialSeconds;
  late String _workDate;
  late bool _billable;
  String? _projectId;
  String? _taskId;
  List<TtTask> _tasks = const [];
  bool _loadingTasks = false;
  bool _tasksReady = false;
  bool _pendingTaskFocus = false;
  String? _taskError;
  String? _validationError;
  int _taskRequest = 0;

  bool get _isEdit => widget.initial != null;
  bool get _canStartTimer => !_isEdit && !widget.timerAlreadyRunning;
  TimeEntry? get _seed => widget.initial ?? widget.cloneFrom;

  TimesheetProjectOption? get _selectedProject {
    for (final p in widget.projects) {
      if (p.id == _projectId) return p;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final seed = _seed;
    final parsed = TimesheetDescription.parse(seed?.description);
    final seconds =
        widget.initial?.durationSeconds ?? widget.seedDurationSeconds ?? 0;
    _initialSeconds = seconds;
    _durationCtrl = TextEditingController(text: _formatDurationInput(seconds));
    _notesCtrl = TextEditingController(text: parsed.notes);
    _notesFocus = FocusNode();
    _workDate = widget.initial?.workDate ?? widget.defaultWorkDate;
    _billable = seed?.isBillable ?? true;
    if (widget.projects.any((project) => project.id == seed?.projectId)) {
      _projectId = seed?.projectId;
      _taskId = seed?.taskId;
    }
    if (_projectId != null) {
      _loadTasks(_projectId!, preferTaskId: _taskId);
    }
  }

  @override
  void dispose() {
    _durationCtrl.dispose();
    _notesCtrl.dispose();
    _notesFocus.dispose();
    super.dispose();
  }

  void _focusTaskSelect() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _taskSelectController.open();
    });
  }

  void _focusNotes() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _notesFocus.requestFocus();
    });
  }

  static String _formatDurationInput(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final h = safe ~/ 3600;
    final m = (safe % 3600) ~/ 60;
    return '$h:${m.toString().padLeft(2, '0')}';
  }

  static String _formatDateLabel(String ymd) {
    final parsed = DateTime.tryParse(ymd);
    if (parsed == null) return ymd;
    final dd = parsed.day.toString().padLeft(2, '0');
    final mm = parsed.month.toString().padLeft(2, '0');
    return '$dd.$mm.${parsed.year}';
  }

  int _parseDurationSeconds() {
    final raw = _durationCtrl.text
        .trim()
        .replaceAll(',', '.')
        .replaceAll(' ', '');
    if (raw.isEmpty) return 0;
    if (raw.contains(':')) {
      final parts = raw.split(':');
      final hours = int.tryParse(parts[0]) ?? 0;
      final minutes = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      return hours * 3600 + minutes * 60;
    }
    final asNum = double.tryParse(raw);
    if (asNum != null) {
      final hours = asNum.floor();
      final minutes = ((asNum - hours) * 60).round();
      return hours * 3600 + minutes * 60;
    }
    return 0;
  }

  Future<void> _loadTasks(
    String projectId, {
    String? preferTaskId,
    bool clearTask = false,
  }) async {
    final request = ++_taskRequest;
    TimesheetProjectOption? project;
    for (final p in widget.projects) {
      if (p.id == projectId) {
        project = p;
        break;
      }
    }
    final seed = _seed;
    final clientId = (project?.clientId.trim().isNotEmpty == true)
        ? project!.clientId.trim()
        : (seed?.projectId == projectId ? (seed?.clientId?.trim() ?? '') : '');
    setState(() {
      _tasks = const [];
      _taskError = null;
      _tasksReady = false;
      _loadingTasks = clientId.isNotEmpty;
      if (clearTask) _taskId = null;
    });
    if (clientId.isEmpty) {
      setState(() {
        _loadingTasks = false;
        _tasksReady = true;
        _taskError = 'У проекта нет clientId — задачи задач недоступен';
      });
      return;
    }
    try {
      final result = await widget.loadTasks(
        clientId: clientId,
        projectId: projectId,
      );
      if (!mounted || request != _taskRequest) return;
      var openTaskSelect = false;
      setState(() {
        _loadingTasks = false;
        _tasksReady = true;
        result.fold(
          (failure) {
            _taskError = failure.message;
            _tasks = const [];
            _pendingTaskFocus = false;
          },
          (tasks) {
            _tasks = tasks;
            _applyDefaultTask(tasks, preferTaskId: preferTaskId ?? _taskId);
            if (_pendingTaskFocus && tasks.isNotEmpty) {
              _pendingTaskFocus = false;
              openTaskSelect = true;
            } else {
              _pendingTaskFocus = false;
            }
          },
        );
      });
      if (openTaskSelect) _focusTaskSelect();
    } catch (error) {
      if (!mounted || request != _taskRequest) return;
      setState(() {
        _loadingTasks = false;
        _tasksReady = true;
        _taskError = '$error';
        _tasks = const [];
        _pendingTaskFocus = false;
      });
    }
  }

  void _applyDefaultTask(List<TtTask> tasks, {String? preferTaskId}) {
    if (tasks.isEmpty) {
      if (!_isEdit) _taskId = null;
      return;
    }
    TtTask? match;
    if (preferTaskId != null && preferTaskId.isNotEmpty) {
      for (final t in tasks) {
        if (t.id == preferTaskId) {
          match = t;
          break;
        }
      }
    }
    final preferred = widget.preferredTaskName?.trim();
    if (match == null && preferred != null && preferred.isNotEmpty) {
      for (final t in tasks) {
        if (t.name.trim().toLowerCase() == preferred.toLowerCase()) {
          match = t;
          break;
        }
      }
      match ??= OutlookCalendarHelpers.matchTelephoneCallsTask(
        tasks: tasks,
        nameOf: (t) => t.name,
      );
    }
    match ??= tasks.first;
    _taskId = match.id;
    _billable = match.billableByDefault;
  }

  String _resolveTaskName() {
    for (final t in _tasks) {
      if (t.id == _taskId) return t.name;
    }
    if (_isEdit &&
        _projectId == widget.initial!.projectId &&
        _taskId == widget.initial!.taskId) {
      return TimesheetDescription.parse(widget.initial!.description).task;
    }
    return '';
  }

  String? _resolveProjectName() {
    for (final p in widget.projects) {
      if (p.id == _projectId) return p.name;
    }
    return _seed?.projectName;
  }

  TimesheetEntryDraft? _buildDraft({required bool startTimer}) {
    if (_projectId == null || _projectId!.isEmpty) {
      setState(() => _validationError = 'Выберите проект');
      return null;
    }
    if (_loadingTasks || !_tasksReady) {
      setState(() => _validationError = 'Дождитесь загрузки задач');
      return null;
    }
    if (_tasks.isEmpty && (_taskId == null || _taskId!.isEmpty)) {
      setState(() => _validationError = 'Нет задач для выбранного проекта');
      return null;
    }
    if (_taskId == null || _taskId!.isEmpty) {
      setState(() => _validationError = 'Выберите задачу');
      return null;
    }
    final notes = _notesCtrl.text.trim();
    if (notes.isNotEmpty && notes.length < 5) {
      setState(() => _validationError = 'Примечание — минимум 5 символов');
      return null;
    }
    var seconds = _parseDurationSeconds();
    if (_isEdit &&
        _durationCtrl.text.trim() == _formatDurationInput(_initialSeconds)) {
      seconds = _initialSeconds;
    }
    if (!startTimer && seconds < 60) {
      setState(() => _validationError = 'Минимум 1 минута');
      return null;
    }
    return TimesheetEntryDraft(
      entryId: widget.initial?.id,
      workDate: _workDate,
      durationSeconds: startTimer ? 0 : seconds,
      isBillable: _billable,
      taskName: _resolveTaskName(),
      notes: _notesCtrl.text,
      projectId: _projectId,
      projectName: _resolveProjectName(),
      taskId: _taskId,
      startTimer: startTimer,
    );
  }

  void _submit() {
    final seconds = _parseDurationSeconds();
    final startTimer = !_isEdit && seconds < 60 && _canStartTimer;
    if (!_isEdit && seconds < 60 && !_canStartTimer) {
      setState(() => _validationError = 'Минимум 1 минута');
      return;
    }
    final draft = _buildDraft(startTimer: startTimer);
    if (draft == null) return;
    Navigator.of(context).pop(draft);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(2020);
    final lastDate = TimesheetDates.addDays(now, 365);
    final parsed = DateTime.tryParse(_workDate) ?? now;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: parsed.isBefore(firstDate)
          ? firstDate
          : (parsed.isAfter(lastDate) ? lastDate : parsed),
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked == null || !mounted) return;
    setState(() => _workDate = TimesheetDates.ymd(picked));
  }

  InputDecoration _boxDecoration({String? hint, Widget? suffixIcon}) {
    final scheme = Theme.of(context).colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: scheme.ttBorder),
    );
    return InputDecoration(
      hintText: hint,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: scheme.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 1.4),
      ),
      hintStyle: TextStyle(
        color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
        fontWeight: FontWeight.w500,
        fontSize: 14,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final project = _selectedProject;
    final preview = _formatDurationInput(_parseDurationSeconds());
    final taskSelectEnabled =
        _projectId != null && !_loadingTasks && _tasks.isNotEmpty;

    return AppSheetLayout(
      header: AppSheetHeader(
        icon: _isEdit ? Icons.edit_calendar_outlined : Icons.more_time_rounded,
        caption: 'Учёт времени',
        title: _isEdit ? 'Редактирование' : 'Добавить время',
        subtitle: project?.label,
        trailing: Text(
          preview,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: scheme.primary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        onClose: () => Navigator.of(context).maybePop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Проект / задача',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          TtSearchableSelect<TimesheetProjectOption>(
            value: _projectId,
            items: widget.projects,
            valueOf: (p) => p.id,
            labelOf: (p) => p.label,
            searchTextOf: (p) => '${p.name} ${p.clientName}'.trim(),
            groupOf: (p) =>
                p.clientName.trim().isEmpty ? '—' : p.clientName.trim(),
            placeholder: 'Выберите проект',
            emptyListText: 'Нет проектов',
            selectedBuilder: (p) => _ProjectMenuLabel(
              clientName: p.clientName,
              projectName: p.name,
              selected: true,
            ),
            optionBuilder: (p, {required selected}) => _ProjectMenuLabel(
              clientName: p.clientName,
              projectName: p.name,
            ),
            onSelected: (p) {
              setState(() {
                _projectId = p.id;
                _taskId = null;
                _validationError = null;
                _pendingTaskFocus = true;
              });
              _loadTasks(p.id, clearTask: true);
            },
          ),
          if (project != null) ...[
            const SizedBox(height: 8),
            Text(
              'Валюта проекта: ${project.currency.isEmpty ? '—' : project.currency}'
              '   ·   Язык записей: Английский (ENG)',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (_loadingTasks)
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                minHeight: 3,
                backgroundColor: scheme.primary.withValues(alpha: 0.08),
              ),
            )
          else ...[
            TtSearchableSelect<TtTask>(
              key: ValueKey('task-$_projectId'),
              controller: _taskSelectController,
              value: _taskId,
              items: _tasks,
              enabled: taskSelectEnabled,
              valueOf: (t) => t.id,
              labelOf: (t) => t.name,
              searchTextOf: (t) => t.name,
              placeholder: 'Выберите задачу',
              emptyListText: 'Нет задач',
              orphanSelectedBuilder: (id) => Text(
                widget.initial?.taskLabel.isNotEmpty == true
                    ? widget.initial!.taskLabel
                    : id,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              optionBuilder: (t, {required selected}) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                  Text(
                    t.billableByDefault ? 'Оплачиваемая' : 'Неоплачиваемая',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              onSelected: (t) {
                setState(() {
                  _taskId = t.id;
                  _billable = t.billableByDefault;
                  _validationError = null;
                });
                _focusNotes();
              },
            ),
            if (_projectId != null &&
                _tasksReady &&
                _tasks.isEmpty &&
                _taskError == null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'В справочнике проекта нет задач',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
          if (_taskError != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _projectId == null
                    ? null
                    : () => _loadTasks(_projectId!, preferTaskId: _taskId),
                icon: const AppIcon(Icons.refresh_rounded, size: 18),
                label: Text(
                  _taskError!.contains('clientId')
                      ? _taskError!
                      : 'Не удалось загрузить задачи. Повторить',
                ),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            focusNode: _notesFocus,
            maxLines: 3,
            minLines: 2,
            onChanged: (_) {
              if (_validationError != null) {
                setState(() => _validationError = null);
              }
            },
            decoration: _boxDecoration(hint: 'Примечание (мин. 5 символов)...'),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'ЧАСЫ',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                        ),
                        const SizedBox(width: 4),
                        Tooltip(
                          message: _canStartTimer
                              ? '0:00 запускает таймер'
                              : 'Минимум 1 минута',
                          child: AppIcon(
                            Icons.help_outline_rounded,
                            size: 14,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('timesheet_duration_field'),
                      controller: _durationCtrl,
                      keyboardType: TextInputType.datetime,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9:.,]')),
                      ],
                      onChanged: (_) {
                        if (_validationError != null) {
                          setState(() => _validationError = null);
                        } else {
                          setState(() {});
                        }
                      },
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      decoration: _boxDecoration(hint: '0:00'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ДАТА',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(14),
                        child: InputDecorator(
                          decoration: _boxDecoration(
                            suffixIcon: AppIcon(
                              Icons.calendar_today_outlined,
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          child: Text(
                            _formatDateLabel(_workDate),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _canStartTimer
                ? '$preview — запись в таблице, время на сервер после «Стоп» таймера.'
                : '$preview — фиксированная запись учёта времени.',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          if (_validationError != null) ...[
            const SizedBox(height: 4),
            Text(
              _validationError!,
              style: TextStyle(
                color: scheme.error,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: _isEdit ? 'Обновить' : 'Добавить',
        onPrimary: _submit,
      ),
    );
  }
}

class _ProjectMenuLabel extends StatelessWidget {
  const _ProjectMenuLabel({
    required this.clientName,
    required this.projectName,
    this.selected = false,
  });

  final String clientName;
  final String projectName;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (clientName.trim().isEmpty) {
      return Text(
        projectName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          fontSize: selected ? 15 : 14,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          clientName.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
            fontSize: 11,
            letterSpacing: 0.3,
            height: 1.1,
          ),
        ),
        Text(
          projectName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: selected ? 15 : 14,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}
