import 'package:flutter/material.dart';

import '../../../../../../core/widgets/adaptive_controls.dart';
import '../../../../../../core/widgets/app_controls.dart';
import '../../../../../../core/widgets/app_icon.dart';
import '../../../../domain/entities/chat_entities.dart';
import '../../widgets/adaptive_panel.dart';

Future<void> showPollComposer(
  BuildContext context,
  Future<String?> Function(NewPoll poll) onSubmit,
) => showAdaptivePanel<void>(
  context,
  builder: (_) => PollComposer(onSubmit: onSubmit),
);

Future<void> showChecklistComposer(
  BuildContext context,
  Future<String?> Function(NewChecklist checklist) onSubmit,
) => showAdaptivePanel<void>(
  context,
  builder: (_) => ChecklistComposer(onSubmit: onSubmit),
);

class PollComposer extends StatefulWidget {
  const PollComposer({super.key, required this.onSubmit});

  final Future<String?> Function(NewPoll poll) onSubmit;

  @override
  State<PollComposer> createState() => _PollComposerState();
}

class _PollComposerState extends State<PollComposer> with _Submitting {
  final _question = TextEditingController();
  final _explanation = TextEditingController();
  final _options = [TextEditingController(), TextEditingController()];
  bool _quiz = false;
  bool _multiple = false;
  bool _anonymous = false;
  late TextEditingController _correct = _options.first;

  @override
  void dispose() {
    _question.dispose();
    _explanation.dispose();
    for (final option in _options) {
      option.dispose();
    }
    super.dispose();
  }

  void _remove(TextEditingController option) {
    setState(() {
      _options.remove(option);
      if (_correct == option) _correct = _options.first;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => option.dispose());
  }

  void _publish() {
    final poll = NewPoll.compose(
      isQuiz: _quiz,
      question: _question.text,
      options: [for (final option in _options) option.text],
      allowsMultiple: _multiple,
      isAnonymous: _anonymous,
      correctIndex: _options.indexOf(_correct),
      explanation: _explanation.text,
    );
    submit(poll.problem, () => widget.onSubmit(poll));
  }

  @override
  Widget build(BuildContext context) {
    return _ComposerPage(
      title: 'Опрос или викторина',
      action: 'Опубликовать',
      busy: busy,
      problem: problem,
      onSubmit: _publish,
      children: [
        AppSegmentedControl<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Опрос')),
            ButtonSegment(value: true, label: Text('Викторина')),
          ],
          selected: {_quiz},
          onSelectionChanged: (value) => setState(() => _quiz = value.first),
        ),
        const SizedBox(height: 14),
        AppLabeledField(
          label: 'Вопрос',
          child: AppTextField(
            controller: _question,
            hint: 'Введите вопрос',
            maxLength: NewPoll.maxQuestionLength,
          ),
        ),
        const SizedBox(height: 14),
        AppSectionTitle(
          _quiz ? 'Варианты · отметьте правильный' : 'Варианты ответа',
        ),
        for (final (i, option) in _options.indexed)
          _LineRow(
            key: ObjectKey(option),
            controller: option,
            hint: 'Вариант ${i + 1}',
            removeTooltip: 'Удалить вариант ${i + 1}',
            onRemove: _options.length > NewPoll.minOptions
                ? () => _remove(option)
                : null,
            leading: _quiz
                ? IconButton(
                    tooltip: 'Правильный ответ',
                    visualDensity: VisualDensity.compact,
                    icon: AppIcon(
                      _correct == option
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 22,
                    ),
                    color: Theme.of(context).colorScheme.primary,
                    onPressed: () => setState(() => _correct = option),
                  )
                : null,
          ),
        if (_options.length < NewPoll.maxOptions)
          _AddLine(
            label: 'Добавить вариант',
            onPressed: () =>
                setState(() => _options.add(TextEditingController())),
          ),
        const SizedBox(height: 6),
        if (_quiz)
          AppLabeledField(
            label: 'Пояснение (после ответа)',
            child: AppTextField(
              controller: _explanation,
              hint: 'Необязательно',
              maxLength: NewPoll.maxExplanationLength,
            ),
          )
        else
          _Option(
            title: 'Несколько ответов',
            value: _multiple,
            onChanged: (value) => setState(() => _multiple = value),
          ),
        _Option(
          title: 'Анонимное голосование',
          value: _anonymous,
          onChanged: (value) => setState(() => _anonymous = value),
        ),
      ],
    );
  }
}

class ChecklistComposer extends StatefulWidget {
  const ChecklistComposer({super.key, required this.onSubmit});

  final Future<String?> Function(NewChecklist checklist) onSubmit;

  @override
  State<ChecklistComposer> createState() => _ChecklistComposerState();
}

class _ChecklistComposerState extends State<ChecklistComposer>
    with _Submitting {
  final _title = TextEditingController();
  final _tasks = [TextEditingController()];
  bool _othersComplete = false;
  bool _othersAppend = false;

  @override
  void dispose() {
    _title.dispose();
    for (final task in _tasks) {
      task.dispose();
    }
    super.dispose();
  }

  void _remove(TextEditingController task) {
    setState(() => _tasks.remove(task));
    WidgetsBinding.instance.addPostFrameCallback((_) => task.dispose());
  }

  void _create() {
    final checklist = NewChecklist.compose(
      title: _title.text,
      tasks: [for (final task in _tasks) task.text],
      othersCanComplete: _othersComplete,
      othersCanAppend: _othersAppend,
    );
    submit(checklist.problem, () => widget.onSubmit(checklist));
  }

  @override
  Widget build(BuildContext context) {
    return _ComposerPage(
      title: 'Новый чеклист',
      action: 'Создать',
      busy: busy,
      problem: problem,
      onSubmit: _create,
      children: [
        AppLabeledField(
          label: 'Название',
          child: AppTextField(
            controller: _title,
            hint: 'Например: Подготовка к встрече',
            maxLength: NewChecklist.maxTitleLength,
          ),
        ),
        const SizedBox(height: 14),
        AppSectionTitle('Задачи · ${_tasks.length}/${ChatChecklist.maxTasks}'),
        for (final (i, task) in _tasks.indexed)
          _LineRow(
            key: ObjectKey(task),
            controller: task,
            hint: 'Задача ${i + 1}',
            maxLength: ChatChecklist.maxTaskLength,
            removeTooltip: 'Удалить задачу ${i + 1}',
            onRemove: _tasks.length > 1 ? () => _remove(task) : null,
          ),
        if (_tasks.length < ChatChecklist.maxTasks)
          _AddLine(
            label: 'Добавить задачу',
            onPressed: () =>
                setState(() => _tasks.add(TextEditingController())),
          ),
        const SizedBox(height: 10),
        const AppSectionTitle('Кто ещё может менять список'),
        _Option(
          title: 'Отмечать выполненным',
          subtitle: 'Участники чата смогут ставить и снимать галочки',
          value: _othersComplete,
          onChanged: (value) => setState(() => _othersComplete = value),
        ),
        _Option(
          title: 'Добавлять задачи',
          subtitle: 'Участники смогут дописывать новые пункты',
          value: _othersAppend,
          onChanged: (value) => setState(() => _othersAppend = value),
        ),
      ],
    );
  }
}

mixin _Submitting<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? problem;

  Future<void> submit(String? invalid, Future<String?> Function() send) async {
    if (busy) return;
    if (invalid != null) {
      setState(() => problem = invalid);
      return;
    }
    setState(() {
      busy = true;
      problem = null;
    });
    final failure = await send();
    if (!mounted) return;
    if (failure == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      busy = false;
      problem = failure;
    });
  }
}

class _ComposerPage extends StatelessWidget {
  const _ComposerPage({
    required this.title,
    required this.action,
    required this.busy,
    required this.problem,
    required this.onSubmit,
    required this.children,
  });

  final String title;
  final String action;
  final bool busy;
  final String? problem;
  final VoidCallback onSubmit;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text(title, style: const TextStyle(fontSize: 17)),
      ),
      body: ListView(
        primary: false,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: children,
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppHint(problem!, error: true),
              ),
            FilledButton(
              onPressed: busy ? null : onSubmit,
              child: busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: AppSpinner(strokeWidth: 2),
                    )
                  : Text(action),
            ),
          ],
        ),
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    super.key,
    required this.controller,
    required this.hint,
    required this.removeTooltip,
    required this.onRemove,
    this.leading,
    this.maxLength,
  });

  final TextEditingController controller;
  final String hint;
  final String removeTooltip;
  final VoidCallback? onRemove;
  final Widget? leading;
  final int? maxLength;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        ?leading,
        Expanded(
          child: AppTextField(
            controller: controller,
            hint: hint,
            maxLength: maxLength,
          ),
        ),
        IconButton(
          tooltip: removeTooltip,
          visualDensity: VisualDensity.compact,
          icon: const AppIcon(Icons.close, size: 18),
          onPressed: onRemove,
        ),
      ],
    ),
  );
}

class _AddLine extends StatelessWidget {
  const _AddLine({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: onPressed,
      icon: const AppIcon(Icons.add_rounded, size: 18),
      label: Text(label),
    ),
  );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    value: value,
    onChanged: onChanged,
  );
}
