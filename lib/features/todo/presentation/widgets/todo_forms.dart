import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/todo_models.dart';
import '../todo_files.dart';
import '../todo_ui.dart';
import 'todo_card_sheet.dart';

Future<void> addTodoColumn(BuildContext context) async {
  final cubit = context.todo;
  final title = await showAppTextPromptSheet(
    context: context,
    caption: 'Доска',
    title: 'Новая колонка',
    confirmLabel: 'Добавить',
    hint: 'Название колонки',
    icon: Icons.view_column_outlined,
    minLines: 1,
    maxLines: 1,
    maxLength: 200,
    required: true,
  );
  if (title != null) await cubit.addColumn(title);
}

Future<int?> pickTodoColumn(
  BuildContext context,
  List<TodoColumn> columns, {
  int? current,
}) => showAppActionSheet<int>(
  context: context,
  caption: 'Переместить',
  title: 'Выберите колонку',
  icon: Icons.drive_file_move_outlined,
  actions: [
    for (final c in columns)
      AppSheetActionItem(
        value: c.id,
        icon: Icons.view_column_outlined,
        label: c.title,
        selected: c.id == current,
      ),
  ],
);

Future<void> addTodoCard(
  BuildContext context,
  TodoColumn column,
  TodoFiles files,
) async {
  final id = await showTodoSheet<String>(
    context,
    _AddCardForm(column: column, files: files),
  );
  if (id != null && context.mounted) await openTodoCard(context, id, files);
}

class _AddCardForm extends StatefulWidget {
  const _AddCardForm({required this.column, required this.files});

  final TodoColumn column;
  final TodoFiles files;

  @override
  State<_AddCardForm> createState() => _AddCardFormState();
}

class _AddCardFormState extends State<_AddCardForm> {
  final _title = TextEditingController();
  final _picked = <TodoLocalFile>[];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final files = await widget.files.pickAny();
      if (mounted) setState(() => _picked.addAll(files));
    } catch (_) {
      if (mounted) setState(() => _error = 'Не удалось открыть выбор файла');
    }
  }

  Future<void> _submit() async {
    if (_busy || _title.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final cubit = context.todo;
    final id = await cubit.addCard(
      widget.column.id,
      _title.text,
      files: _picked,
    );
    if (!mounted) return;
    if (id != null) {
      Navigator.of(context).pop(id);
    } else {
      setState(() {
        _busy = false;
        _error = cubit.state.error ?? 'Не удалось добавить карточку';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.add_card_rounded,
      caption: widget.column.title,
      title: 'Новая карточка',
      onClose: () => Navigator.of(context).pop(),
    ),
    bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _title,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: todoField(
            context,
            'Введите название или вставьте ссылку',
          ),
        ),
        const SizedBox(height: 10),
        for (final file in _picked)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InputChip(
              avatar: const AppIcon(Icons.attach_file_rounded, size: 16),
              label: Text(file.name, overflow: TextOverflow.ellipsis),
              deleteButtonTooltipMessage: 'Убрать файл',
              onDeleted: () => setState(() => _picked.remove(file)),
            ),
          ),
        Row(
          children: [
            TextButton.icon(
              onPressed: _busy ? null : _pick,
              icon: const AppIcon(Icons.attach_file_rounded, size: 18),
              label: const Text('Прикрепить файлы'),
            ),
            const SizedBox(width: 4),
            const Expanded(child: TodoHint('До 15 МБ на файл')),
          ],
        ),
        if (_error != null) TodoHint(_error!, error: true),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Добавить',
      busy: _busy,
      onPrimary: _title.text.trim().isEmpty ? null : _submit,
    ),
  );
}
