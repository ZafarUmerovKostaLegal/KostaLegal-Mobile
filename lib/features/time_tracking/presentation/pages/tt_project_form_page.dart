import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/domain/admin_logic.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/tt_projects_logic.dart';
import '../bloc/tt_project_form_cubit.dart';
import '../projects_env.dart';
import '../tt_invoice_ui.dart';
import '../tt_projects_ui.dart';
import '../widgets/tt_client_form.dart';
import '../widgets/tt_project_members.dart';

Future<bool> openProjectForm(
  BuildContext context,
  ProjectsEnv env,
  ProjectInfo project,
) async =>
    await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Изменить проект')),
          body: ProjectFormPage(env: env, project: project),
        ),
      ),
    ) ??
    false;

class ProjectFormPage extends StatelessWidget {
  const ProjectFormPage({
    super.key,
    required this.env,
    this.project,
    this.clientId,
  });

  final ProjectsEnv env;
  final ProjectInfo? project;
  final String? clientId;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        TtProjectFormCubit(env, project: project, clientId: clientId)..load(),
    child: const _FormView(),
  );
}

enum _Field {
  name('Название'),
  code('Код'),
  projectRate('Ставка проекта'),
  budgetAmount('Сумма бюджета'),
  progressAmount('Сумма для прогресса'),
  budgetHours('Лимит часов'),
  packageHours('Часов в месяц'),
  packageFee('Стоимость пакета'),
  alertPercent('Порог предупреждения'),
  notes('Заметки');

  const _Field(this.label);

  final String label;

  bool get isText => this == name || this == code || this == notes;
}

class _FormView extends StatefulWidget {
  const _FormView();

  @override
  State<_FormView> createState() => _FormViewState();
}

class _FormViewState extends State<_FormView> {
  late final TtProjectFormCubit _cubit;
  late final _texts = {
    for (final field in _Field.values)
      field: TextEditingController(text: _initial(field, _cubit.state.form))
        ..addListener(() => _typed(field)),
  };
  late final _started = _cubit.state;
  bool _ownCode = false;
  bool _filling = false;
  bool _left = false;
  String? _numberProblem;

  ProjectForm get _form => _cubit.state.form;

  @override
  void initState() {
    super.initState();
    _cubit = context.read();
    _ownCode = !_started.creating;
  }

  @override
  void dispose() {
    for (final controller in _texts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  static String _initial(_Field field, ProjectForm form) => switch (field) {
    _Field.name => form.name,
    _Field.code => form.code,
    _Field.notes => form.notes,
    _Field.projectRate => amountText(form.projectRate),
    _Field.budgetAmount => amountText(form.budgetAmount),
    _Field.progressAmount => amountText(form.progressAmount),
    _Field.budgetHours => amountText(form.budgetHours),
    _Field.packageHours => amountText(form.packageHours),
    _Field.packageFee => amountText(form.packageFee),
    _Field.alertPercent => amountText(form.alertPercent),
  };

  void _typed(_Field field) {
    final text = _texts[field]!.text;
    double? number() => parseAmount(text);
    final form = _form;
    final next = switch (field) {
      _Field.name => form.copyWith(name: text),
      _Field.code => form.copyWith(code: text),
      _Field.notes => form.copyWith(notes: text),
      _Field.projectRate => form.copyWith(projectRate: number),
      _Field.budgetAmount => form.copyWith(budgetAmount: number),
      _Field.progressAmount => form.copyWith(progressAmount: number),
      _Field.budgetHours => form.copyWith(budgetHours: number),
      _Field.packageHours => form.copyWith(packageHours: number),
      _Field.packageFee => form.copyWith(packageFee: number),
      _Field.alertPercent => form.copyWith(alertPercent: number),
    };
    if (next == form) return;
    if (field == _Field.code && !_filling) _ownCode = text.trim().isNotEmpty;
    if (_numberProblem != null) setState(() => _numberProblem = null);
    _cubit.edit(next);
    if (field == _Field.name) _suggestCode();
  }

  void _suggestCode() {
    if (_ownCode) return;
    final code = _cubit.suggestedCode(_form.name);
    if (code == null) return;
    _filling = true;
    _texts[_Field.code]!.text = code;
    _filling = false;
  }

  bool get _dirty {
    final state = _cubit.state;
    Set<int> ids(TtProjectFormState state) => {
      for (final member in state.members) member.id,
    };
    final form = state.creating
        ? state.form.copyWith(code: '', currency: '')
        : state.form;
    final initial = state.creating
        ? _started.form.copyWith(code: '', currency: '')
        : _started.form;
    return form != initial ||
        state.members.any((member) => member.typed != null) ||
        ids(state).length != state.savedIds.length ||
        !ids(state).containsAll(state.savedIds) ||
        (state.savedFlat != null && state.savedFlat != state.flat);
  }

  Future<void> _askLeave() async {
    final leave = await showAppConfirmSheet(
      context: context,
      icon: Icons.warning_amber_rounded,
      title: 'Выйти без сохранения?',
      message: 'Введённые данные не сохранятся.',
      confirmLabel: 'Выйти',
      cancelLabel: 'Остаться',
      danger: true,
    );
    if (leave && mounted) _leave(null);
  }

  void _leave(Object? result) {
    setState(() => _left = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(result);
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    for (final field in _Field.values) {
      final problem = field.isText || !_shown(field)
          ? null
          : numberProblem(_texts[field]!.text, field.label);
      if (problem != null) {
        setState(() => _numberProblem = problem);
        return;
      }
    }
    final creating = _cubit.state.creating;
    final (project, message) = await _cubit.save();
    if (project == null || !mounted) return;
    if (message != null) context.showAppMessage(message);
    if (!creating) return _leave(true);
    if (Navigator.of(context).canPop()) return _leave(project);
    context.go(
      AppRoutes.projectDetailPath(project.id, clientId: project.clientId),
    );
  }

  bool _shown(_Field field) {
    final form = _form;
    final plain =
        form.type != ProjectType.hourPackage &&
        form.type != ProjectType.noBudget;
    return switch (field) {
      _Field.projectRate => form.type.usesRates && form.projectRateMode,
      _Field.budgetAmount => plain && form.budget.hasMoney,
      _Field.progressAmount =>
        plain &&
            form.type != ProjectType.fixedFee &&
            form.budget != ProjectBudgetKind.hours,
      _Field.budgetHours => plain && form.budget.hasHours,
      _Field.packageHours ||
      _Field.packageFee => form.type == ProjectType.hourPackage,
      _Field.alertPercent => form.type != ProjectType.noBudget && form.alerts,
      _ => true,
    };
  }

  Future<void> _pickClient(TtProjectFormState state) async {
    final client = await pickClient(context, [
      for (final client in state.clients)
        if (!client.archived) client,
    ], selected: state.clientId);
    if (client == null || !mounted) return;
    _cubit.selectClient(client);
    _afterClient();
  }

  Future<void> _addClient() async {
    final added = await showClientForm(context, onSave: _cubit.addClient);
    if (added && mounted) _afterClient();
  }

  void _afterClient() {
    _ownCode = false;
    _suggestCode();
  }

  Future<void> _pickDay({required bool start}) async {
    final form = _form;
    final now = DateTime.parse(_cubit.today);
    final current = start ? form.start : form.end ?? form.start;
    final date = await showAppDatePicker(
      context: context,
      initialDate: DateTime.tryParse(current ?? '') ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 20),
      helpText: start ? 'Дата начала' : 'Дата окончания',
    );
    if (date == null || !mounted) return;
    final day = toIsoDay(date);
    _cubit.edit(
      start ? _form.copyWith(start: () => day) : _form.copyWith(end: () => day),
    );
  }

  Future<void> _pickCurrency() async {
    final picked = await pickCurrency(context, _form.currency);
    if (picked != null && mounted) {
      _cubit.edit(_form.copyWith(currency: picked));
    }
  }

  Future<void> _pickType() async {
    final picked = await showAppActionSheet<ProjectType>(
      context: context,
      icon: Icons.payments_outlined,
      title: 'Тип проекта',
      actions: [
        for (final type in ProjectType.values)
          AppSheetActionItem(
            value: type,
            icon: Icons.payments_outlined,
            label: type.label,
            hint: _typeHint(type),
            selected: type == _form.type,
          ),
      ],
    );
    if (picked != null && mounted) {
      _cubit.edit(withProjectType(_form, picked));
    }
  }

  static String _typeHint(ProjectType type) => switch (type) {
    ProjectType.hourly => 'Оплата по часам, можно задать лимит',
    ProjectType.fixedFee => 'Одна сумма за весь проект',
    ProjectType.nonBillable => 'Часы не выставляются клиенту',
    ProjectType.hourPackage => 'Часы в месяц за фиксированную сумму',
    ProjectType.noBudget => 'Оплата по часам без лимита',
  };

  Future<void> _pickBudget() async {
    final fixed = _form.type == ProjectType.fixedFee;
    final picked = await showAppActionSheet<ProjectBudgetKind>(
      context: context,
      icon: Icons.savings_outlined,
      title: 'Как считать бюджет',
      actions: [
        for (final kind in ProjectBudgetKind.values)
          if (!fixed || kind.hasMoney)
            AppSheetActionItem(
              value: kind,
              icon: Icons.savings_outlined,
              label: kind.label,
              selected: kind == _form.budget,
            ),
      ],
    );
    if (picked != null && mounted) {
      _cubit.edit(_form.copyWith(budget: picked));
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<TtProjectFormCubit, TtProjectFormState>(
        builder: (context, state) => PopScope(
          canPop: _left || (!state.saving && !_dirty),
          onPopInvokedWithResult: (popped, _) {
            if (!popped && !state.saving) _askLeave();
          },
          child: Scaffold(
            body: ResponsivePageBody(
              edgeToEdge: true,
              child: state.loading
                  ? const Center(child: AppSpinner())
                  : Column(
                      children: [
                        Expanded(
                          child: IgnorePointer(
                            ignoring: state.saving,
                            child: _fields(context, state),
                          ),
                        ),
                        _footer(context, state),
                      ],
                    ),
            ),
          ),
        ),
      );

  Widget _footer(BuildContext context, TtProjectFormState state) {
    final problem = _numberProblem ?? state.problem;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        PageInsets.gutterOf(context),
        8,
        PageInsets.gutterOf(context),
        MediaQuery.paddingOf(context).bottom + 10,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (problem != null) AppErrorBanner(problem),
          FilledButton(
            style: appButtonStyle.copyWith(
              minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
            ),
            onPressed: state.saving || state.error != null ? null : _save,
            child: state.saving
                ? const SizedBox.square(
                    dimension: 20,
                    child: AppSpinner(strokeWidth: 2),
                  )
                : Text(state.creating ? 'Создать проект' : 'Сохранить'),
          ),
        ],
      ),
    );
  }

  Widget _text(
    _Field field, {
    String? label,
    String hint = '0',
    bool required = false,
    Widget? suffix,
  }) => AppLabeledField(
    label: label ?? field.label,
    required: required,
    child: AppTextField(
      key: ValueKey('project-${field.name}'),
      controller: _texts[field]!,
      hint: hint,
      suffix: suffix,
      keyboard: field.isText ? null : ttMoneyKeyboard,
      capitalize: field == _Field.name || field == _Field.notes,
      lines: field == _Field.notes ? 3 : 1,
      maxLength: switch (field) {
        _Field.name => 500,
        _Field.code => 64,
        _Field.notes => 5000,
        _ => 18,
      },
    ),
  );

  Widget _switch(
    String title,
    bool value,
    ValueChanged<bool> onChanged, {
    String? note,
  }) => SwitchListTile.adaptive(
    value: value,
    onChanged: onChanged,
    contentPadding: EdgeInsets.zero,
    title: Text(title, style: adminTitleStyle(context).copyWith(fontSize: 14)),
    subtitle: note == null ? null : Text(note, style: adminNoteStyle(context)),
  );

  Widget _pair(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: left),
      const SizedBox(width: 8),
      Expanded(child: right),
    ],
  );

  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [AppSectionTitle(title), ...children],
      ),
    ),
  );

  Widget _fields(BuildContext context, TtProjectFormState state) =>
      SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          PageInsets.gutterOf(context),
          12,
          PageInsets.gutterOf(context),
          8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.error case final error?)
              AppErrorBanner(error, onRetry: _cubit.load),
            _section('Основное', _main(state)),
            _section('Оплата и бюджет', _budget(state.form)),
            _section('Сотрудники', [ProjectMembersField(state: state)]),
            if (state.creating || state.showsFlat)
              _section('Задачи', _tasks(state)),
            _section('Дополнительно', [
              _text(_Field.notes, hint: 'Важное о проекте'),
              _switch(
                'Счета без подтверждения партнёра',
                state.form.skipPartnerConfirmation,
                (value) =>
                    _cubit.edit(_form.copyWith(skipPartnerConfirmation: value)),
                note:
                    'Счёт можно выставить, не дожидаясь, пока партнёр '
                    'проверит отчёт',
              ),
            ]),
          ],
        ),
      );

  List<Widget> _main(TtProjectFormState state) {
    final form = state.form;
    return [
      if (state.creating)
        AppLabeledField(
          label: 'Клиент',
          required: true,
          child: Row(
            children: [
              Expanded(
                child: AppPickerField(
                  value: state.client?.name,
                  placeholder: 'Выберите клиента',
                  leading: Icons.business_outlined,
                  onTap: () => _pickClient(state),
                ),
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.add_rounded,
                tooltip: 'Новый клиент',
                onPressed: _addClient,
              ),
            ],
          ),
        ),
      _text(
        _Field.name,
        hint: 'Например, Сопровождение сделки',
        required: true,
      ),
      _text(
        _Field.code,
        hint: 'KL-XXXX-01/01',
        suffix: state.creating && state.client != null
            ? IconButton(
                tooltip: 'Подобрать код',
                onPressed: _afterClient,
                icon: const AppIcon(Icons.auto_fix_high_rounded, size: 19),
              )
            : null,
      ),
      _pair(
        AppLabeledField(
          label: 'Начало',
          child: AppPickerField(
            value: form.start == null ? null : formatDay(form.start!),
            placeholder: 'Не указано',
            icon: Icons.calendar_today_rounded,
            onTap: () => _pickDay(start: true),
            onClear: () => _cubit.edit(_form.copyWith(start: () => null)),
          ),
        ),
        AppLabeledField(
          label: 'Окончание',
          child: AppPickerField(
            value: form.end == null ? null : formatDay(form.end!),
            placeholder: 'Без срока',
            icon: Icons.calendar_today_rounded,
            onTap: () => _pickDay(start: false),
            onClear: () => _cubit.edit(_form.copyWith(end: () => null)),
          ),
        ),
      ),
      AppLabeledField(
        label: 'Язык записей времени',
        child: AppSegmentedControl<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Английский')),
            ButtonSegment(value: true, label: Text('Русский')),
          ],
          selected: {form.russianRecords},
          onSelectionChanged: (value) =>
              _cubit.edit(_form.copyWith(russianRecords: value.first)),
        ),
      ),
    ];
  }

  List<Widget> _budget(ProjectForm form) => [
    AppLabeledField(
      label: 'Тип проекта',
      child: AppPickerField(
        value: form.type.label,
        placeholder: '',
        onTap: _pickType,
      ),
    ),
    AppLabeledField(
      label: 'Валюта',
      child: AppPickerField(
        value: form.currency,
        placeholder: '',
        onTap: _pickCurrency,
      ),
    ),
    if (form.type == ProjectType.hourPackage)
      _pair(
        _text(_Field.packageHours, required: true),
        _text(
          _Field.packageFee,
          label: 'Стоимость, ${form.currency}',
          required: true,
        ),
      )
    else if (form.type != ProjectType.noBudget)
      AppLabeledField(
        label: 'Как считать бюджет',
        child: AppPickerField(
          value: form.budget.label,
          placeholder: '',
          onTap: _pickBudget,
        ),
      ),
    if (_shown(_Field.budgetAmount))
      _text(
        _Field.budgetAmount,
        label: form.type == ProjectType.fixedFee
            ? 'Сумма гонорара, ${form.currency}'
            : 'Лимит, ${form.currency}',
        required: form.type == ProjectType.fixedFee,
      ),
    if (_shown(_Field.budgetHours)) _text(_Field.budgetHours, required: true),
    if (_shown(_Field.progressAmount)) ...[
      _text(
        _Field.progressAmount,
        label: 'Сумма для полосы прогресса, ${form.currency}',
        hint: 'Необязательно',
      ),
    ],
    if (form.type.usesRates) ...[
      AppLabeledField(
        label: 'Ставка в час',
        child: AppSegmentedControl<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Личная')),
            ButtonSegment(value: true, label: Text('Одна на всех')),
          ],
          selected: {form.projectRateMode},
          onSelectionChanged: (value) =>
              _cubit.edit(_form.copyWith(projectRateMode: value.first)),
        ),
      ),
      if (form.projectRateMode)
        _text(
          _Field.projectRate,
          label: 'Ставка проекта, ${form.currency}',
          required: true,
        ),
    ],
    if (form.type != ProjectType.noBudget) ...[
      _switch(
        'Обновлять бюджет каждый месяц',
        form.monthlyReset,
        (value) => _cubit.edit(_form.copyWith(monthlyReset: value)),
      ),
      _switch(
        'Учитывать расходы в бюджете',
        form.budgetWithExpenses,
        (value) => _cubit.edit(_form.copyWith(budgetWithExpenses: value)),
      ),
      _switch(
        'Предупреждать о расходе бюджета',
        form.alerts,
        (value) => _cubit.edit(_form.copyWith(alerts: value)),
      ),
      if (form.alerts)
        _text(_Field.alertPercent, label: 'Когда израсходовано, %'),
    ],
  ];

  List<Widget> _tasks(TtProjectFormState state) => [
    if (state.creating)
      AppLabeledField(
        label: 'Какие задачи добавить',
        child: AppPickerField(
          value:
              'Выбрано ${state.tasks.length} из '
              '${defaultProjectTasks.length}',
          placeholder: '',
          leading: Icons.checklist_rounded,
          onTap: () async {
            final tasks = await pickProjectTasks(context, state.tasks.toSet());
            if (tasks != null && mounted) _cubit.setTasks(tasks);
          },
        ),
      ),
    if (state.showsFlat)
      _switch(
        'Фиксированная оплата $registrationTask',
        state.flat,
        _cubit.setFlat,
        note:
            '${formatMoney(registrationFee, registrationCurrency)} за запись '
            'вместо почасовой ставки',
      ),
  ];
}
