import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/todo_logic.dart';
import '../../domain/todo_models.dart';
import '../bloc/todo_cubit.dart';
import '../todo_files.dart';
import '../todo_ui.dart';
import 'todo_card_panels.dart';
import 'todo_card_tile.dart';
import 'todo_forms.dart';

Future<void> openTodoCard(
  BuildContext context,
  String cardId,
  TodoFiles files,
) => showTodoSheet<void>(
  context,
  TodoCardSheet(cardId: cardId, files: files),
  expand: true,
);

class TodoCardSheet extends StatefulWidget {
  const TodoCardSheet({super.key, required this.cardId, required this.files});

  final String cardId;
  final TodoFiles files;

  @override
  State<TodoCardSheet> createState() => _TodoCardSheetState();
}

class _TodoCardSheetState extends State<TodoCardSheet> {
  late final TodoCubit _cubit = context.todo;
  late final _description = TextEditingController(text: _card?.description);
  final _descriptionFocus = FocusNode();
  final _comment = TextEditingController();
  String _savedDescription = '';
  String? _uploading;
  bool _sending = false;

  TodoCard? get _card => _cubit.state.card(widget.cardId, _cubit.now());

  @override
  void initState() {
    super.initState();
    _savedDescription = _description.text;
    _descriptionFocus.addListener(() {
      if (!_descriptionFocus.hasFocus) _saveDescription();
    });
  }

  @override
  void dispose() {
    _saveDescription();
    _descriptionFocus.dispose();
    _description.dispose();
    _comment.dispose();
    super.dispose();
  }

  void _saveDescription() {
    final card = _card;
    final text = _description.text.trim();
    if (card == null ||
        card.fromCalendar ||
        !_cubit.state.access.canEditCards ||
        text == _savedDescription.trim()) {
      return;
    }
    final previous = _savedDescription;
    _savedDescription = text;
    unawaited(
      _cubit.setDescription(card, text).then((saved) {
        if (!saved && _savedDescription == text) _savedDescription = previous;
      }),
    );
  }

  Future<void> _attach(TodoCard card) async {
    final List<TodoLocalFile> files;
    try {
      files = await widget.files.pickAny();
    } catch (_) {
      if (mounted) context.todoMessage('Не удалось открыть выбор файла');
      return;
    }
    for (final file in files) {
      if (!mounted) return;
      setState(() => _uploading = file.name);
      await _cubit.addAttachment(card, file);
    }
    if (mounted) setState(() => _uploading = null);
  }

  Future<void> _send(TodoCard card) async {
    final text = _comment.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final ok = await _cubit.addComment(card, text);
    if (!mounted) return;
    if (ok) _comment.clear();
    setState(() => _sending = false);
  }

  Future<void> _rename(TodoCard card) async {
    final title = await showAppTextPromptSheet(
      context: context,
      caption: 'Карточка',
      title: 'Название карточки',
      confirmLabel: 'Сохранить',
      hint: 'Название',
      initialValue: card.title,
      minLines: 2,
      maxLines: 4,
      maxLength: 500,
      required: true,
    );
    if (title != null && title != card.title) {
      await _cubit.renameCard(card, title);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TodoCubit, TodoState>(
      builder: (context, state) {
        final card = state.card(widget.cardId, _cubit.now());
        if (card == null) {
          return AppSheetLayout(
            header: AppSheetHeader(
              title: 'Карточка недоступна',
              onClose: () => Navigator.of(context).pop(),
            ),
            body: const TodoEmpty(
              icon: Icons.inventory_2_outlined,
              title: 'Карточка перемещена в архив или удалена',
            ),
          );
        }
        final editable = state.access.canEditCards;
        final full = editable && !card.fromCalendar;
        final columnId = state.columnOf(card.id, _cubit.now());
        final columns = state.board?.activeColumns ?? const <TodoColumn>[];
        final columnTitle =
            columns.where((c) => c.id == columnId).firstOrNull?.title ?? '';
        return AppSheetLayout(
          header: _Header(
            columnTitle: columnTitle,
            onColumn: editable && columns.length > 1
                ? () async {
                    final target = await pickTodoColumn(
                      context,
                      columns,
                      current: columnId,
                    );
                    if (target != null && target != columnId) {
                      await _cubit.moveCard(card, target);
                    }
                  }
                : null,
            onAttach: full && _uploading == null ? () => _attach(card) : null,
          ),
          bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.error != null) ...[
                TodoHint(state.error!, error: true),
                const SizedBox(height: 10),
              ],
              _title(card, full),
              _meta(card, state),
              if (full) ...[const SizedBox(height: 14), _tools(card)],
              if (!full) ...[
                const SizedBox(height: 12),
                TodoHint(
                  card.fromCalendar
                      ? 'Событие Outlook: редактируются только колонка '
                            'на доске и архив.'
                      : 'Режим просмотра: доску нельзя редактировать.',
                ),
              ],
              if (full || card.attachments.isNotEmpty) _attachments(card, full),
              if (card.checklist.isNotEmpty)
                TodoChecklistSection(card: card, editable: full),
              const TodoSectionTitle('Описание', icon: Icons.notes_rounded),
              TextField(
                controller: _description,
                focusNode: _descriptionFocus,
                readOnly: !full,
                minLines: 3,
                maxLines: 12,
                textCapitalization: TextCapitalization.sentences,
                decoration: todoField(
                  context,
                  full
                      ? 'Добавить более подробное описание...'
                      : 'Описания нет',
                ),
              ),
              _activity(card, state, full),
            ],
          ),
          footer: editable
              ? SizedBox(
                  height: 42,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _saveDescription();
                      unawaited(_cubit.archiveCard(card));
                      Navigator.of(context).pop();
                    },
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const AppIcon(Icons.archive_outlined, size: 18),
                    label: const Text('Архивировать'),
                  ),
                )
              : null,
        );
      },
    );
  }

  Widget _title(TodoCard card, bool full) {
    final scheme = context.todoScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!card.fromCalendar) ...[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: TodoCheckCircle(
              done: card.completed,
              onTap: full
                  ? () => _cubit.setCompleted(card, completed: !card.completed)
                  : null,
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: InkWell(
            onTap: full ? () => _rename(card) : null,
            borderRadius: BorderRadius.circular(8),
            child: Text(
              card.title,
              style: TextStyle(
                fontSize: 18,
                height: 1.35,
                fontWeight: FontWeight.w700,
                decoration: card.completed ? TextDecoration.lineThrough : null,
                color: card.completed
                    ? scheme.onSurfaceVariant
                    : scheme.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _meta(TodoCard card, TodoState state) {
    final start = state.startDates[card.id];
    final due = card.dueAt;
    if (card.labels.isEmpty &&
        start == null &&
        due == null &&
        card.participantIds.isEmpty) {
      return const SizedBox.shrink();
    }
    final dates = [
      if (start != null) todoShortDate(start),
      if (due != null) '${todoShortDate(due)}, ${todoTime(due)}',
    ].join(' → ');
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final l in card.labels) TodoLabelChip(l),
          if (dates.isNotEmpty)
            _Pill(
              icon: const AppIcon(
                Icons.calendar_today_outlined,
                size: 14,
                color: Color(0xFF92400E),
              ),
              text: card.calendarTime == null
                  ? dates
                  : '${todoShortDate(due!)}, ${card.calendarTime}',
              color: const Color(0xFFFEF3C7),
              textColor: const Color(0xFF92400E),
            ),
          for (final id in card.participantIds)
            _Pill(
              icon: TodoAvatar(person: state.person(id), size: 20),
              text: state.person(id).label,
            ),
        ],
      ),
    );
  }

  Widget _tools(TodoCard card) {
    void open(Widget panel) => unawaited(showTodoSheet<void>(context, panel));
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _Tool(
          icon: Icons.sell_outlined,
          label: 'Метки',
          onTap: () => open(TodoLabelsPanel(cardId: card.id)),
        ),
        _Tool(
          icon: Icons.calendar_today_outlined,
          label: 'Даты',
          onTap: () => open(TodoDatesPanel(cardId: card.id)),
        ),
        _Tool(
          icon: Icons.checklist_rounded,
          label: 'Чек-лист',
          onTap: () => open(TodoChecklistPanel(cardId: card.id)),
        ),
        _Tool(
          icon: Icons.group_outlined,
          label: 'Участники',
          onTap: () => open(TodoParticipantsPanel(cardId: card.id)),
        ),
      ],
    );
  }

  Widget _attachments(TodoCard card, bool full) {
    final scheme = context.todoScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TodoSectionTitle('Вложения', icon: Icons.attach_file_rounded),
        for (final a in card.attachments)
          _AttachmentRow(
            attachment: a,
            onOpen: a.mediaUrl == null ? null : () => _openAttachment(a),
            onDelete: full && a.id > 0
                ? () => _removeAttachment(card, a)
                : null,
          ),
        if (full)
          Material(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: _uploading == null ? () => _attach(card) : null,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    if (_uploading == null)
                      AppIcon(
                        Icons.upload_file_rounded,
                        size: 20,
                        color: scheme.primary,
                      )
                    else
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: AppSpinner(strokeWidth: 2),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _uploading == null
                            ? card.attachments.isEmpty
                                  ? 'Выберите файл'
                                  : 'Добавить ещё файл'
                            : 'Загрузка: $_uploading…',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    const TodoHint('до 15 МБ'),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _openAttachment(TodoAttachment a) async {
    if (a.isImage) {
      await showTodoSheet<void>(
        context,
        AppSheetLayout(
          header: AppSheetHeader(
            icon: Icons.image_outlined,
            title: a.name,
            onClose: () => Navigator.of(context).pop(),
          ),
          scrollable: false,
          bodyPadding: EdgeInsets.zero,
          body: InteractiveViewer(
            maxScale: 5,
            child: Center(
              child: TodoMediaImage(
                path: a.mediaUrl!,
                fit: BoxFit.contain,
                placeholder: const Center(child: AppSpinner()),
              ),
            ),
          ),
          footer: AppSheetFooterButtons(
            primaryLabel: 'Скачать',
            secondaryLabel: 'Закрыть',
            onPrimary: () => _download(a),
          ),
        ),
        expand: true,
      );
      return;
    }
    await _download(a);
  }

  Future<void> _download(TodoAttachment a) async {
    try {
      final saved = await widget.files.save(
        a.name,
        await _cubit.media(a.mediaUrl!),
      );
      if (saved && mounted) context.todoMessage('Файл сохранён');
    } catch (_) {
      if (mounted) context.todoMessage('Не удалось открыть файл');
    }
  }

  Future<void> _removeAttachment(TodoCard card, TodoAttachment a) async {
    final ok = await showAppConfirmSheet(
      context: context,
      title: 'Удалить вложение?',
      message: 'Файл «${a.name}» будет удалён без возможности вернуть.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (ok) await _cubit.deleteAttachment(card, a);
  }

  Widget _activity(TodoCard card, TodoState state, bool full) {
    final scheme = context.todoScheme;
    final comments = [...card.comments]
      ..sort(
        (a, b) =>
            (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)),
      );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TodoSectionTitle('Активность', icon: Icons.chat_bubble_outline),
        if (full) ...[
          TextField(
            controller: _comment,
            minLines: 1,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: todoField(
              context,
              'Написать комментарий…',
              suffix: _comment.text.trim().isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Отправить',
                      onPressed: _sending ? null : () => _send(card),
                      icon: AppIcon(
                        Icons.send_rounded,
                        size: 20,
                        color: scheme.primary,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (comments.isEmpty) const TodoHint('Комментариев пока нет'),
        for (final c in comments)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TodoAvatar(person: state.person(c.userId), size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.body,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      TodoHint(
                        [
                          state.person(c.userId).label,
                          if (c.createdAt != null)
                            '${todoShortDate(c.createdAt!)}, '
                                '${todoTime(c.createdAt!)}',
                        ].join(' · '),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.columnTitle,
    required this.onColumn,
    required this.onAttach,
  });

  final String columnTitle;
  final VoidCallback? onColumn;
  final VoidCallback? onAttach;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    return Row(
      children: [
        Flexible(
          child: Material(
            color: scheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: onColumn,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        columnTitle.isEmpty ? 'Карточка' : columnTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    if (onColumn != null)
                      AppIcon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: scheme.primary,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Spacer(),
        if (onAttach != null)
          IconButton(
            tooltip: 'Прикрепить файл',
            onPressed: onAttach,
            icon: const AppIcon(Icons.attach_file_rounded, size: 20),
          ),
        IconButton(
          tooltip: 'Закрыть',
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(Icons.close_rounded, size: 20),
        ),
      ],
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    return ActionChip(
      avatar: AppIcon(icon, size: 16, color: scheme.onSurfaceVariant),
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      backgroundColor: scheme.surface,
      side: BorderSide(color: scheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onPressed: onTap,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.text,
    this.color,
    this.textColor,
  });

  final Widget icon;
  final String text;
  final Color? color;
  final Color? textColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(6, 4, 9, 4),
    decoration: BoxDecoration(
      color: color ?? context.todoScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: textColor ?? context.todoScheme.onSurface,
            ),
          ),
        ),
      ],
    ),
  );
}

class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({
    required this.attachment,
    required this.onOpen,
    required this.onDelete,
  });

  final TodoAttachment attachment;
  final VoidCallback? onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final icon = AppSheetIconTile(
      icon: attachment.isImage
          ? Icons.image_outlined
          : Icons.insert_drive_file_outlined,
      size: 38,
    );
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            if (attachment.isImage && attachment.mediaUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox.square(
                  dimension: 38,
                  child: TodoMediaImage(
                    path: attachment.mediaUrl!,
                    cacheWidth: 120,
                    placeholder: icon,
                  ),
                ),
              )
            else
              icon,
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attachment.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (todoFileSize(attachment.sizeBytes).isNotEmpty)
                    TodoHint(todoFileSize(attachment.sizeBytes)),
                ],
              ),
            ),
            if (onDelete != null)
              IconButton(
                tooltip: 'Удалить вложение',
                onPressed: onDelete,
                icon: AppIcon(
                  Icons.close_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
