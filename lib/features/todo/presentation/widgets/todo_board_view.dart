import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/todo_logic.dart';
import '../../domain/todo_models.dart';
import '../../domain/todo_view_memory.dart';
import '../bloc/todo_cubit.dart';
import '../todo_files.dart';
import '../todo_ui.dart';
import 'todo_card_sheet.dart';
import 'todo_card_tile.dart';
import 'todo_column_header.dart';
import 'todo_forms.dart';

const double todoColumnWidth = 280;
const double _collapsedWidth = 52;

sealed class TodoDrag {
  const TodoDrag();
}

class TodoCardDrag extends TodoDrag {
  const TodoCardDrag(this.cardId);

  final String cardId;
}

class TodoColumnDrag extends TodoDrag {
  const TodoColumnDrag(this.columnId);

  final int columnId;
}

class TodoBoardView extends StatefulWidget {
  const TodoBoardView({super.key, required this.state, required this.files});

  final TodoState state;
  final TodoFiles files;

  @override
  State<TodoBoardView> createState() => _TodoBoardViewState();
}

class _SavedScrollController extends ScrollController {
  _SavedScrollController(this._read) : super(keepScrollOffset: false);

  final double Function() _read;

  @override
  double get initialScrollOffset => _read();
}

class _TodoBoardViewState extends State<TodoBoardView> {
  late final _memory = context.todo.memory;
  late final int _boardId = widget.state.board!.id;
  late final TodoScroll _saved =
      _memory?.scroll(_boardId) ?? const TodoScroll();
  late double _boardOffset = _saved.board;
  late final _listOffsets = {..._saved.columns};
  late final ScrollController _board = _SavedScrollController(
    () => _boardOffset,
  );
  final _lists = <int, ScrollController>{};
  final _slot = ValueNotifier<(int, int)?>(null);
  Timer? _scroller;
  Offset? _pointer;

  @override
  void dispose() {
    _scroller?.cancel();
    _board.dispose();
    for (final c in _lists.values) {
      c.dispose();
    }
    _slot.dispose();
    super.dispose();
  }

  ScrollController _listOf(int columnId) => _lists.putIfAbsent(
    columnId,
    () => _SavedScrollController(() => _listOffsets[columnId] ?? 0),
  );

  bool _onScroll(ScrollNotification notification) {
    if (notification is! ScrollEndNotification || widget.state.search != '') {
      return false;
    }
    if (_board.positions.length == 1) _boardOffset = _board.offset;
    for (final MapEntry(:key, :value) in _lists.entries) {
      if (value.positions.length == 1) _listOffsets[key] = value.offset;
    }
    _memory?.rememberScroll(
      _boardId,
      TodoScroll(board: _boardOffset, columns: {..._listOffsets}),
    );
    return false;
  }

  void _dragUpdate(Offset pointer) {
    if (!mounted) return;
    _pointer = pointer;
    _scroller ??= Timer.periodic(
      const Duration(milliseconds: 16),
      (_) => _autoScroll(),
    );
  }

  void _dragEnd() {
    _scroller?.cancel();
    _scroller = null;
    _pointer = null;
    if (mounted) _slot.value = null;
  }

  double _step(double value, double low, double high, double edge) {
    if (value < low + edge) return (value - low - edge) / edge * 14;
    if (value > high - edge) return (value - high + edge) / edge * 14;
    return 0;
  }

  void _nudge(ScrollController controller, double delta) {
    if (delta == 0 || controller.positions.length != 1) return;
    final position = controller.position;
    final next = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (next != position.pixels) position.jumpTo(next);
  }

  Rect? _rectOf(BuildContext? context) {
    final box = context?.findRenderObject();
    return box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
  }

  void _autoScroll() {
    final pointer = _pointer;
    final area = mounted ? _rectOf(context) : null;
    if (pointer == null || area == null) return;
    _nudge(_board, _step(pointer.dx, area.left, area.right, 44));
    final list = _lists[_slot.value?.$1];
    if (list == null || list.positions.length != 1) return;
    final rect = _rectOf(list.position.context.notificationContext);
    if (rect != null) {
      _nudge(list, _step(pointer.dy, rect.top, rect.bottom, 48));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final columns = state.columns(context.todo.now());
    final gutter = PageInsets.gutterOf(context);
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ListView.separated(
        key: const ValueKey('todo-board'),
        controller: _board,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 12),
        itemCount: columns.length + (state.access.canEditStructure ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) => i == columns.length
            ? Align(
                alignment: Alignment.topCenter,
                child: _AddColumn(onTap: () => addTodoColumn(context)),
              )
            : Align(
                key: ValueKey(columns[i].column.id),
                alignment: Alignment.topCenter,
                child: _Column(
                  view: columns[i],
                  state: state,
                  files: widget.files,
                  slot: _slot,
                  controller: _listOf(columns[i].column.id),
                  onDragUpdate: _dragUpdate,
                  onDragEnd: _dragEnd,
                ),
              ),
      ),
    );
  }
}

class _AddColumn extends StatelessWidget {
  const _AddColumn({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    return SizedBox(
      width: todoColumnWidth,
      child: CustomPaint(
        foregroundPainter: _DashedBorder(scheme.outline),
        child: Material(
          color: scheme.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  AppIcon(
                    Icons.add_rounded,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Добавьте еще одну колонку',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.7),
          const Radius.circular(16),
        ),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = color;
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 11) {
        canvas.drawPath(metric.extractPath(at, at + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

class _Column extends StatefulWidget {
  const _Column({
    required this.view,
    required this.state,
    required this.files,
    required this.slot,
    required this.controller,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final TodoColumnView view;
  final TodoState state;
  final TodoFiles files;
  final ValueNotifier<(int, int)?> slot;
  final ScrollController controller;
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  State<_Column> createState() => _ColumnState();
}

class _ColumnState extends State<_Column> {
  final _keys = <String, GlobalKey>{};

  TodoColumn get _column => widget.view.column;

  int _indexAt(double y, String draggedId) {
    var index = 0;
    var result = 0;
    for (final card in widget.view.cards) {
      if (card.id == draggedId) continue;
      final box = _keys[card.id]?.currentContext?.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        final middle = box.localToGlobal(box.size.center(Offset.zero)).dy;
        if (y < middle) return index;
        result = index + 1;
      }
      index++;
    }
    return result;
  }

  int _lineAt(int index, String draggedId) {
    final dragged = widget.view.cards.indexWhere((c) => c.id == draggedId);
    return dragged >= 0 && index > dragged ? index + 1 : index;
  }

  void _move(DragTargetDetails<TodoDrag> details) {
    if (details.data case TodoCardDrag(:final cardId)) {
      widget.slot.value = (
        _column.id,
        _lineAt(_indexAt(details.offset.dy, cardId), cardId),
      );
    }
  }

  void _accept(DragTargetDetails<TodoDrag> details) {
    final cubit = context.todo;
    switch (details.data) {
      case TodoCardDrag(:final cardId):
        cubit.dropCard(cardId, _column.id, _indexAt(details.offset.dy, cardId));
      case TodoColumnDrag(:final columnId):
        cubit.swapColumns(columnId, _column.id);
    }
    widget.slot.value = null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final collapsed = widget.state.isCollapsed(_column);
    return DragTarget<TodoDrag>(
      onWillAcceptWithDetails: (details) => switch (details.data) {
        TodoCardDrag() => true,
        TodoColumnDrag(:final columnId) => columnId != _column.id,
      },
      onMove: _move,
      onLeave: (_) {
        if (widget.slot.value?.$1 == _column.id) widget.slot.value = null;
      },
      onAcceptWithDetails: _accept,
      builder: (context, candidates, _) => Container(
        width: collapsed ? _collapsedWidth : todoColumnWidth,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow.withValues(
            alpha: widget.state.board?.backgroundPath == null
                ? 1
                : scheme.brightness == Brightness.dark
                ? 0.9
                : 0.96,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            width: candidates.isEmpty ? 1 : 2,
            color: candidates.isEmpty ? scheme.outlineVariant : scheme.primary,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: collapsed ? _collapsed(context) : _expanded(context),
        ),
      ),
    );
  }

  Widget _collapsed(BuildContext context) {
    final scheme = context.todoScheme;
    return Semantics(
      button: true,
      label: 'Развернуть колонку ${_column.title}',
      child: InkWell(
        onTap: () => context.todo.toggleCollapsed(_column),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                Icons.keyboard_double_arrow_right_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 10),
              TodoCountBadge(widget.view.all.length),
              const SizedBox(height: 10),
              Flexible(
                child: RotatedBox(
                  quarterTurns: 1,
                  child: Text(
                    _column.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _expanded(BuildContext context) {
    final scheme = context.todoScheme;
    final view = widget.view;
    final editable = widget.state.access.canEditStructure;
    Widget header = TodoColumnHeader(view: view, state: widget.state);
    if (editable) {
      header = LongPressDraggable<TodoDrag>(
        data: TodoColumnDrag(_column.id),
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragUpdate: (d) => widget.onDragUpdate(d.globalPosition),
        onDragEnd: (_) => widget.onDragEnd(),
        feedback: _ColumnGhost(title: _column.title),
        childWhenDragging: Opacity(opacity: 0.4, child: header),
        child: header,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (view.done > 0)
          LinearProgressIndicator(
            value: view.done / view.all.length,
            minHeight: 3,
            color: todoDone,
            backgroundColor: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        Flexible(
          child: ValueListenableBuilder<(int, int)?>(
            valueListenable: widget.slot,
            builder: (context, slot, _) => _cards(
              context,
              slot != null && slot.$1 == _column.id ? slot.$2 : null,
            ),
          ),
        ),
        if (editable)
          InkWell(
            onTap: () => addTodoCard(context, _column, widget.files),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  AppIcon(Icons.add_rounded, size: 19, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Добавить карточку',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _cards(BuildContext context, int? slot) {
    final cards = widget.view.cards;
    if (cards.isEmpty && slot == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: TodoHint(
          widget.view.all.isEmpty ? 'Пока нет карточек' : 'Ничего не найдено',
        ),
      );
    }
    return ListView.builder(
      controller: widget.controller,
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      itemCount: cards.length + 1,
      itemBuilder: (context, i) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (slot == i)
            Container(
              key: const ValueKey('todo-drop-line'),
              height: 4,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: context.todoScheme.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          if (i < cards.length)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: KeyedSubtree(
                key: _keys.putIfAbsent(cards[i].id, GlobalKey.new),
                child: _card(context, cards[i]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, TodoCard card) {
    final state = widget.state;
    final readOnly = !state.access.canEditCards;
    return TodoCardTile(
      card: card,
      person: state.person,
      readOnly: readOnly,
      onTap: () => openTodoCard(context, card.id, widget.files),
      onLongPress: () => _menu(context, card),
      onToggle: () =>
          context.todo.setCompleted(card, completed: !card.completed),
      handle: readOnly
          ? null
          : Draggable<TodoDrag>(
              data: TodoCardDrag(card.id),
              dragAnchorStrategy: pointerDragAnchorStrategy,
              onDragStarted: HapticFeedback.selectionClick,
              onDragUpdate: (d) => widget.onDragUpdate(d.globalPosition),
              onDragEnd: (_) => widget.onDragEnd(),
              feedback: _CardGhost(
                theme: Theme.of(context),
                child: TodoCardTile(
                  card: card,
                  person: state.person,
                  readOnly: readOnly,
                ),
              ),
              child: Semantics(
                label: 'Перетащить карточку',
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 1, 8, 10),
                  child: AppIcon(
                    Icons.drag_indicator_rounded,
                    size: 20,
                    color: context.todoScheme.onSurfaceVariant.withValues(
                      alpha: 0.7,
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Future<void> _menu(BuildContext context, TodoCard card) async {
    final cubit = context.todo;
    final editable = widget.state.access.canEditCards;
    final columns = [
      for (final v in widget.state.columns(cubit.now()))
        if (v.column.id != _column.id) v.column,
    ];
    final action = await showAppActionSheet<String>(
      context: context,
      caption: 'Карточка',
      title: card.title,
      icon: Icons.sticky_note_2_outlined,
      actions: [
        const AppSheetActionItem(
          value: 'open',
          icon: Icons.visibility_outlined,
          label: 'Открыть',
        ),
        if (editable && !card.fromCalendar)
          AppSheetActionItem(
            value: 'done',
            icon: Icons.check_rounded,
            label: card.completed
                ? 'Снять отметку выполнено'
                : 'Отметить выполнено',
          ),
        const AppSheetActionItem(
          value: 'copy',
          icon: Icons.copy_rounded,
          label: 'Копировать название',
        ),
        if (editable && columns.isNotEmpty)
          const AppSheetActionItem(
            value: 'move',
            icon: Icons.drive_file_move_outlined,
            label: 'Переместить',
          ),
        if (editable)
          const AppSheetActionItem(
            value: 'archive',
            icon: Icons.archive_outlined,
            label: 'Архивировать',
            separated: true,
          ),
      ],
    );
    if (!context.mounted) return;
    switch (action) {
      case 'open':
        await openTodoCard(context, card.id, widget.files);
      case 'done':
        await cubit.setCompleted(card, completed: !card.completed);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: card.title));
        if (context.mounted) context.todoMessage('Название скопировано');
      case 'move':
        final target = await pickTodoColumn(context, columns);
        if (target != null) await cubit.moveCard(card, target);
      case 'archive':
        await cubit.archiveCard(card);
    }
  }
}

class _CardGhost extends StatelessWidget {
  const _CardGhost({required this.theme, required this.child});

  final ThemeData theme;
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(-20, -22),
    child: Transform.rotate(
      angle: 0.03,
      child: Theme(
        data: theme,
        child: SizedBox(
          width: todoColumnWidth - 16,
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(12),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class _ColumnGhost extends StatelessWidget {
  const _ColumnGhost({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(-40, -24),
    child: Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(14),
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
    ),
  );
}
