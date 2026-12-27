import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/todo_logic.dart';
import '../../domain/todo_models.dart';
import '../bloc/todo_cubit.dart';
import '../todo_ui.dart';

class _CardPanel extends StatelessWidget {
  const _CardPanel({
    required this.cardId,
    required this.title,
    required this.icon,
    required this.builder,
  });

  final String cardId;
  final String title;
  final IconData icon;
  final Widget Function(BuildContext context, TodoCard card, TodoState state)
  builder;

  @override
  Widget build(BuildContext context) => BlocBuilder<TodoCubit, TodoState>(
    builder: (context, state) {
      final card = state.card(cardId, context.todo.now());
      return AppSheetLayout(
        header: AppSheetHeader(
          icon: icon,
          caption: 'Карточка',
          title: title,
          onClose: () => Navigator.of(context).pop(),
        ),
        bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        body: card == null
            ? const TodoHint('Карточка недоступна')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.error != null) ...[
                    TodoHint(state.error!, error: true),
                    const SizedBox(height: 10),
                  ],
                  builder(context, card, state),
                ],
              ),
      );
    },
  );
}

class TodoLabelsPanel extends StatefulWidget {
  const TodoLabelsPanel({super.key, required this.cardId});

  final String cardId;

  @override
  State<TodoLabelsPanel> createState() => _TodoLabelsPanelState();
}

class _TodoLabelsPanelState extends State<TodoLabelsPanel> {
  final _title = TextEditingController();
  String _color = todoLabelColors[5];
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _create(TodoCard card) async {
    if (_busy || _title.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final ok = await context.todo.createLabel(card, _title.text, _color);
    if (!mounted) return;
    if (ok) _title.clear();
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => _CardPanel(
    cardId: widget.cardId,
    title: 'Метки доски',
    icon: Icons.sell_outlined,
    builder: (context, card, state) {
      final labels = state.board?.labels ?? const <TodoLabel>[];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TodoHint('Выберите метку или создайте новую на доске'),
          const SizedBox(height: 12),
          if (labels.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in labels)
                  _LabelOption(
                    label: l,
                    selected: card.labels.any((x) => x.id == l.id),
                    onTap: () => context.todo.toggleLabel(card, l),
                  ),
              ],
            ),
            const SizedBox(height: 18),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final hex in todoLabelColors)
                Semantics(
                  button: true,
                  selected: hex == _color,
                  label: 'Цвет $hex',
                  child: InkResponse(
                    onTap: () => setState(() => _color = hex),
                    radius: 22,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: todoColor(hex),
                      ),
                      child: hex == _color
                          ? const AppIcon(
                              Icons.check_rounded,
                              size: 18,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            maxLength: 200,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _create(card),
            decoration: todoField(
              context,
              'Новая метка на доске...',
              suffix: IconButton(
                tooltip: 'Создать метку',
                onPressed: _busy || _title.text.trim().isEmpty
                    ? null
                    : () => _create(card),
                icon: const AppIcon(Icons.add_rounded),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _LabelOption extends StatelessWidget {
  const _LabelOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final TodoLabel label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = todoColor(label.color);
    final foreground = selected
        ? onTodoColor(color)
        : context.todoScheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected)
                  AppIcon(Icons.check_rounded, size: 16, color: foreground)
                else
                  AppIcon(Icons.circle, size: 12, color: color),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label.title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TodoDatesPanel extends StatelessWidget {
  const TodoDatesPanel({super.key, required this.cardId});

  final String cardId;

  Future<DateTime?> _pickDay(BuildContext context, DateTime? initial) {
    final now = context.todo.now();
    return showAppDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 20),
    );
  }

  Future<void> _due(BuildContext context, TodoCard card) async {
    final cubit = context.todo;
    final day = await _pickDay(context, card.dueAt);
    if (day == null) return;
    final due = card.dueAt;
    await cubit.setDue(
      card,
      DateTime(
        day.year,
        day.month,
        day.day,
        due?.hour ?? 23,
        due?.minute ?? 59,
      ),
    );
  }

  Future<void> _time(BuildContext context, TodoCard card) async {
    final cubit = context.todo;
    final due = card.dueAt!;
    final time = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(due),
    );
    if (time == null) return;
    await cubit.setDue(
      card,
      DateTime(due.year, due.month, due.day, time.hour, time.minute),
    );
  }

  @override
  Widget build(BuildContext context) => _CardPanel(
    cardId: cardId,
    title: 'Даты',
    icon: Icons.calendar_today_outlined,
    builder: (context, card, state) {
      final start = state.startDates[card.id];
      final due = card.dueAt;
      String day(DateTime? d) =>
          d == null ? 'Не указано' : '${todoShortDate(d)} ${d.year}';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetAction(
            icon: Icons.play_arrow_rounded,
            label: 'Начало',
            hint: day(start),
            onTap: () async {
              final cubit = context.todo;
              final value = await _pickDay(context, start);
              if (value != null) cubit.setStart(card, value);
            },
          ),
          AppSheetAction(
            icon: Icons.flag_outlined,
            label: 'Срок',
            hint: day(due),
            onTap: () => _due(context, card),
          ),
          AppSheetAction(
            icon: Icons.schedule_rounded,
            label: 'Время срока',
            hint: due == null ? 'Сначала выберите срок' : todoTime(due),
            enabled: due != null,
            onTap: () => _time(context, card),
          ),
          if (due != null || start != null)
            AppSheetAction(
              icon: Icons.event_busy_outlined,
              label: due == null ? 'Сбросить начало' : 'Сбросить срок',
              danger: true,
              onTap: () {
                if (due == null) {
                  context.todo.setStart(card, null);
                } else {
                  context.todo.setDue(card, null);
                }
              },
            ),
          const SizedBox(height: 8),
          const TodoHint(
            '«Начало» хранится только до закрытия раздела, '
            'на сервере сохраняется срок.',
          ),
        ],
      );
    },
  );
}

class TodoChecklistPanel extends StatelessWidget {
  const TodoChecklistPanel({super.key, required this.cardId});

  final String cardId;

  @override
  Widget build(BuildContext context) => _CardPanel(
    cardId: cardId,
    title: 'Чек-лист',
    icon: Icons.checklist_rounded,
    builder: (context, card, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in card.checklist) _CheckRow(card: card, item: item),
        const SizedBox(height: 6),
        _NewCheckItem(card: card, autofocus: true),
      ],
    ),
  );
}

class TodoChecklistSection extends StatelessWidget {
  const TodoChecklistSection({
    super.key,
    required this.card,
    required this.editable,
  });

  final TodoCard card;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final progress = card.checklistDone / card.checklist.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TodoSectionTitle(
          'Чек-лист',
          icon: Icons.checklist_rounded,
          trailing: Text(
            '${(progress * 100).round()}%',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            color: todoDone,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(height: 6),
        for (final item in card.checklist)
          _CheckRow(card: card, item: item, editable: editable),
        if (editable) _NewCheckItem(card: card),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.card,
    required this.item,
    this.editable = true,
  });

  final TodoCard card;
  final TodoCheckItem item;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final enabled = editable && item.id > 0;
    return InkWell(
      onTap: enabled ? () => context.todo.toggleCheckItem(card, item) : null,
      borderRadius: BorderRadius.circular(10),
      child: Row(
        children: [
          IgnorePointer(
            child: Checkbox.adaptive(
              value: item.done,
              onChanged: enabled ? (_) {} : null,
              activeColor: todoDone,
              checkColor: Colors.white,
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                item.title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  decoration: item.done ? TextDecoration.lineThrough : null,
                  color: item.done ? scheme.onSurfaceVariant : scheme.onSurface,
                ),
              ),
            ),
          ),
          if (enabled)
            IconButton(
              tooltip: 'Удалить пункт',
              onPressed: () => context.todo.deleteCheckItem(card, item),
              icon: AppIcon(
                Icons.close_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _NewCheckItem extends StatefulWidget {
  const _NewCheckItem({required this.card, this.autofocus = false});

  final TodoCard card;
  final bool autofocus;

  @override
  State<_NewCheckItem> createState() => _NewCheckItemState();
}

class _NewCheckItemState extends State<_NewCheckItem> {
  final _title = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _title.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _title.text.trim();
    if (text.isEmpty) return;
    setState(_title.clear);
    _focus.requestFocus();
    final ok = await context.todo.addCheckItem(widget.card, text);
    if (!ok && mounted && _title.text.isEmpty) {
      setState(() => _title.text = text);
    }
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _title,
    focusNode: _focus,
    autofocus: widget.autofocus,
    maxLength: 500,
    textCapitalization: TextCapitalization.sentences,
    onChanged: (_) => setState(() {}),
    onSubmitted: (_) => _add(),
    decoration: todoField(
      context,
      'Новый пункт...',
      suffix: IconButton(
        tooltip: 'Добавить пункт',
        onPressed: _title.text.trim().isEmpty ? null : _add,
        icon: const AppIcon(Icons.add_rounded),
      ),
    ),
  );
}

class TodoParticipantsPanel extends StatelessWidget {
  const TodoParticipantsPanel({super.key, required this.cardId});

  final String cardId;

  @override
  Widget build(BuildContext context) => _CardPanel(
    cardId: cardId,
    title: 'Участники',
    icon: Icons.group_outlined,
    builder: (context, card, state) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final id in card.participantIds)
          TodoPersonTile(
            person: state.person(id),
            trailing: IconButton(
              tooltip: 'Убрать участника',
              onPressed: () => context.todo.toggleParticipant(card, id),
              icon: const AppIcon(Icons.close_rounded, size: 18),
            ),
          ),
        if (card.participantIds.isNotEmpty) const SizedBox(height: 10),
        TodoPeoplePicker(
          selected: const {},
          exclude: card.participantIds.toSet(),
          empty: 'Нет пользователей для добавления',
          height: 280,
          onToggle: (id) => context.todo.toggleParticipant(card, id),
        ),
      ],
    ),
  );
}
