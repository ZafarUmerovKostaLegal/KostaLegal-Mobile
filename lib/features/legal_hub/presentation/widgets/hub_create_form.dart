import 'package:flutter/material.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';
import '../hub_ui.dart';

class HubCreateForm extends StatefulWidget {
  const HubCreateForm({
    super.key,
    required this.repository,
    required this.user,
    required this.teams,
    required this.onSave,
    this.matter,
  });

  final HubRepository repository;
  final User? user;
  final List<HubTeam> teams;
  final Future<({HubTask? task, String? error})> Function(HubDraft draft)
  onSave;
  final HubMatter? matter;

  @override
  State<HubCreateForm> createState() => _HubCreateFormState();
}

class _HubCreateFormState extends State<HubCreateForm> {
  final _title = TextEditingController();
  final _instructions = TextEditingController();
  late final List<HubPerson> _mates = _people();
  late HubMatter? _matter = widget.matter;
  late DateTime? _internal = _inDays(2);
  late DateTime? _client = _inDays(4);
  late List<HubPerson> _assignees = [
    for (final person in _mates)
      if (person.id == widget.user?.id) person,
  ];
  List<HubPerson> _reviewers = const [];
  HubPriority _priority = HubPriority.normal;
  bool _approval = false;
  bool _saving = false;
  bool _loadingMatters = false;
  List<HubMatter>? _matters;
  String? _error;

  DateTime _inDays(int days) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + days);
  }

  List<HubPerson> _people() {
    final mates = hubMates(widget.teams);
    final user = widget.user;
    return [
      if (user != null && !mates.any((person) => person.id == user.id))
        HubPerson(id: user.id, name: user.displayName),
      ...mates,
    ];
  }

  @override
  void dispose() {
    _title.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _pickMatter() async {
    if (_loadingMatters) return;
    setState(() {
      _loadingMatters = true;
      _error = null;
    });
    try {
      _matters ??= await widget.repository.matters();
    } catch (e) {
      _error = userErrorText(e);
    }
    if (!mounted) return;
    setState(() => _loadingMatters = false);
    final matters = _matters;
    if (matters == null) return;
    final matter = await pickHubMatter(context, matters);
    if (matter != null && mounted) setState(() => _matter = matter);
  }

  Future<void> _pickPeople({required bool reviewers}) async {
    final people = await pickHubPeople(
      context,
      title: reviewers ? 'Проверяющие' : 'Ответственные',
      people: _mates,
      selected: reviewers ? _reviewers : _assignees,
      required: !reviewers,
    );
    if (people == null || !mounted) return;
    setState(() => reviewers ? _reviewers = people : _assignees = people);
  }

  Future<void> _pickPriority() async {
    final priority = await pickHubPriority(context, _priority);
    if (priority != null && mounted) setState(() => _priority = priority);
  }

  Future<void> _pickDate(HubDate kind) async {
    final client = kind == HubDate.client;
    final day = await pickHubDate(
      context,
      client ? _client : _internal,
      title: kind.label,
    );
    if (day == null || !mounted) return;
    setState(() => client ? _client = day : _internal = day);
  }

  Future<void> _save() async {
    if (_saving) return;
    final draft = HubDraft(
      title: _title.text,
      matter: _matter,
      dueOn: _client,
      internalOn: _internal,
      priority: _priority,
      assignees: _assignees,
      reviewers: _reviewers,
      instructions: _instructions.text,
      approval: _approval,
    );
    final problem = hubDraftProblem(draft);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await widget.onSave(draft);
    if (!mounted) return;
    if (result.task case final task?) {
      Navigator.pop(context, task);
      return;
    }
    setState(() {
      _saving = false;
      _error = result.error;
    });
  }

  String? _names(List<HubPerson> people) => people.isEmpty
      ? null
      : [
          for (final person in people)
            hubPersonName(person.id, _mates, known: person.name),
        ].join(', ');

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AppSheetLayout(
      header: const AppSheetHeader(
        icon: Icons.task_alt_rounded,
        caption: 'Legal Hub',
        title: 'Новая задача',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppLabeledField(
            label: 'Название',
            required: true,
            child: AppTextField(
              key: const ValueKey('hub-title'),
              controller: _title,
              hint: 'Что нужно сделать',
              maxLength: hubTitleLimit,
            ),
          ),
          AppLabeledField(
            label: 'Проект',
            required: true,
            child: AppPickerField(
              value: _loadingMatters ? null : _matter?.label,
              placeholder: _loadingMatters ? 'Загрузка…' : 'Выберите проект',
              onTap: _pickMatter,
            ),
          ),
          AppLabeledField(
            label: 'Ответственные',
            required: true,
            child: AppPickerField(
              value: _names(_assignees),
              placeholder: 'Выберите сотрудников',
              onTap: () => _pickPeople(reviewers: false),
            ),
          ),
          AppLabeledField(
            label: 'Проверяющие',
            child: AppPickerField(
              value: _names(_reviewers),
              placeholder:
                  _assignees.any((person) => person.id == widget.user?.id)
                  ? 'Не выбраны'
                  : 'Вы — по умолчанию',
              onTap: () => _pickPeople(reviewers: true),
              onClear: () => setState(() => _reviewers = const []),
            ),
          ),
          AppLabeledField(
            label: HubDate.internal.label,
            child: AppPickerField(
              value: _internal == null ? null : hubDate(_internal),
              placeholder: 'Не указан',
              icon: Icons.event_outlined,
              onTap: () => _pickDate(HubDate.internal),
              onClear: () => setState(() => _internal = null),
            ),
          ),
          AppLabeledField(
            label: HubDate.client.label,
            required: true,
            child: AppPickerField(
              value: _client == null ? null : hubDate(_client),
              placeholder: 'Выберите дату',
              icon: Icons.event_outlined,
              onTap: () => _pickDate(HubDate.client),
            ),
          ),
          AppLabeledField(
            label: 'Приоритет',
            child: AppPickerField(
              value: _priority.label,
              placeholder: '',
              onTap: _pickPriority,
            ),
          ),
          AppLabeledField(
            label: 'Инструкции',
            child: AppTextField(
              key: const ValueKey('hub-instructions'),
              controller: _instructions,
              hint: 'Необязательно',
              lines: 3,
              maxLength: hubTextLimit,
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _approval,
              onChanged: (value) => setState(() => _approval = value),
              title: const Text(
                'Обязательное согласование партнёра',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error case final error?) AppErrorBanner(error),
          AppSheetFooterButtons(
            primaryLabel: 'Создать',
            onPrimary: _saving ? null : _save,
            secondaryLabel: 'Отмена',
            onSecondary: _saving ? () {} : null,
            busy: _saving,
          ),
        ],
      ),
    ),
  );
}
