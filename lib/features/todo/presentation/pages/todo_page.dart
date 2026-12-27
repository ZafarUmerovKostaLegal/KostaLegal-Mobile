import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/system_ui.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/todo_models.dart';
import '../bloc/todo_cubit.dart';
import '../todo_files.dart';
import '../todo_ui.dart';
import '../widgets/todo_archive_sheet.dart';
import '../widgets/todo_board_view.dart';
import '../widgets/todo_boards_sheet.dart';
import '../widgets/todo_people_sheets.dart';
import '../widgets/todo_photo_theme.dart';
import '../widgets/todo_planner_sheet.dart';

class TodoPage extends StatelessWidget {
  const TodoPage({
    super.key,
    this.files = const DeviceTodoFiles(),
    this.openInvites = false,
    this.onBack,
  });

  final TodoFiles files;
  final bool openInvites;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => TodoPhotoTheme(
    child: _TodoView(files: files, openInvites: openInvites, onBack: onBack),
  );
}

class _TodoView extends StatefulWidget {
  const _TodoView({
    required this.files,
    required this.openInvites,
    required this.onBack,
  });

  final TodoFiles files;
  final bool openInvites;
  final VoidCallback? onBack;

  @override
  State<_TodoView> createState() => _TodoViewState();
}

class _TodoViewState extends State<_TodoView> {
  late final TodoCubit _cubit = context.todo;
  late final AppLifecycleListener _lifecycle;
  final _search = TextEditingController();
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _cubit.refresh);
    _cubit.load();
    if (widget.openInvites) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showTodoInvites(context);
      });
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _menu(TodoState state) async {
    final board = state.board;
    final access = state.access;
    final editable = board != null && access.canEditStructure;
    final invites = state.invites.length;
    final archived = state.archiveCount(_cubit.now());
    final action = await showAppActionSheet<String>(
      context: context,
      caption: 'Доска',
      title: board == null ? 'Список дел' : _title(board),
      icon: Icons.dashboard_outlined,
      actions: [
        if (board != null)
          AppSheetActionItem(
            value: 'archive',
            icon: Icons.inventory_2_outlined,
            label: 'Архив',
            hint: archived == 0 ? null : 'В архиве: $archived',
          ),
        AppSheetActionItem(
          value: 'invites',
          icon: Icons.mail_outline_rounded,
          label: 'Приглашения',
          hint: invites == 0 ? null : 'Ожидают ответа: $invites',
        ),
        if (editable) ...const [
          AppSheetActionItem(
            value: 'rename',
            icon: Icons.edit_outlined,
            label: 'Переименовать доску',
            separated: true,
          ),
          AppSheetActionItem(
            value: 'background',
            icon: Icons.image_outlined,
            label: 'Фон рабочей области',
          ),
        ],
        if (editable && board.backgroundPath != null)
          const AppSheetActionItem(
            value: 'clear',
            icon: Icons.hide_image_outlined,
            label: 'Убрать фон',
          ),
        if (editable)
          const AppSheetActionItem(
            value: 'members',
            icon: Icons.group_outlined,
            label: 'Участники доски',
          ),
        if (board != null) ...const [
          AppSheetActionItem(
            value: 'export',
            icon: Icons.download_rounded,
            label: 'Экспорт данных',
            separated: true,
          ),
          AppSheetActionItem(
            value: 'import',
            icon: Icons.upload_rounded,
            label: 'Импорт данных',
            hint: 'JSON из Kosta или Trello',
          ),
        ],
        if (board != null && access.canDeleteBoard)
          const AppSheetActionItem(
            value: 'delete',
            icon: Icons.delete_outline_rounded,
            label: 'Удалить доску',
            danger: true,
            separated: true,
          ),
      ],
    );
    if (!mounted) return;
    if (action == 'invites') return showTodoInvites(context);
    if (board == null) return;
    switch (action) {
      case 'archive':
        await showTodoArchive(context);
      case 'rename':
        await renameTodoBoard(context, board.id, board.title);
      case 'background':
        final file = await widget.files.pickImage();
        if (file != null) await _cubit.uploadBackground(file);
      case 'clear':
        await _cubit.removeBackground();
      case 'members':
        await showTodoMembers(context);
      case 'export':
        await _export();
      case 'import':
        final file = await widget.files.pickJson();
        if (file == null) return;
        if (mounted) context.todoMessage('Импорт…');
        if (await _cubit.importBoard(file) && mounted) {
          context.todoMessage('Доска импортирована');
        }
      case 'delete':
        await _delete(board);
    }
  }

  Future<void> _export() async {
    context.todoMessage('Экспорт…');
    final export = await _cubit.exportBoard();
    if (export == null) return;
    try {
      final saved = await widget.files.save(
        export.name,
        Uint8List.fromList(export.bytes),
      );
      if (saved && mounted) context.todoMessage('Файл сохранён');
    } catch (_) {
      if (mounted) context.todoMessage('Не удалось экспортировать доску');
    }
  }

  Future<void> _delete(TodoBoard board) async {
    final ok = await showAppConfirmSheet(
      context: context,
      title: 'Удалить доску?',
      message:
          'Доска «${_title(board)}» будет удалена вместе с колонками '
          'и карточками. Это нельзя отменить.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (ok && await _cubit.deleteBoard() && mounted) {
      context.todoMessage('Доска удалена');
    }
  }

  void _closeSearch() {
    _search.clear();
    _cubit.setSearch('');
    setState(() => _searching = false);
  }

  static String _title(TodoBoard board) =>
      board.title.trim().isEmpty ? 'Доска ${board.id}' : board.title;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TodoCubit, TodoState>(
      listener: (context, state) {
        if (state.search.isEmpty && _search.text.isNotEmpty) _closeSearch();
      },
      builder: (context, state) {
        final board = state.board;
        final background = board?.backgroundPath;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppSystemUi.overlayFor(context.todoScheme.brightness),
          child: PopScope(
            canPop: !_searching,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _closeSearch();
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (background != null) ...[
                  TodoMediaImage(path: background),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x330F172A),
                          Color(0x590F172A),
                          Color(0x8C0F172A),
                        ],
                      ),
                    ),
                  ),
                ],
                if (background != null) const _StatusBarShade(),
                SafeArea(
                  bottom: false,
                  child: ResponsivePageBody(
                    edgeToEdge: true,
                    maxWidth: double.infinity,
                    top: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PageGutter(child: _toolbar(state)),
                        if (state.invites.isNotEmpty)
                          PageGutter(
                            child: _Banner(
                              icon: Icons.mail_outline_rounded,
                              text:
                                  'У вас ${todoCount(state.invites.length, 'приглашение', 'приглашения', 'приглашений')} на доски.',
                              action: 'Открыть',
                              onTap: () => showTodoInvites(context),
                            ),
                          ),
                        if (state.error != null)
                          PageGutter(
                            child: _Banner(
                              icon: Icons.error_outline_rounded,
                              text: state.error!,
                              action: 'Понятно',
                              error: true,
                              onTap: _cubit.clearError,
                            ),
                          ),
                        if (board != null) ...[
                          if (state.access.isParticipant ||
                              state.access.isViewer)
                            PageGutter(
                              child: _Banner(
                                icon: Icons.info_outline_rounded,
                                text: state.access.isParticipant
                                    ? 'Вы отмечены только на отдельных задачах — '
                                          'пустые колонки здесь нормально, полный '
                                          'канбан не отображается.'
                                    : 'Режим просмотра: доску нельзя редактировать.',
                              ),
                            ),
                        ],
                        const SizedBox(height: 4),
                        Expanded(child: _body(state)),
                        SizedBox(
                          height: MediaQuery.viewPaddingOf(context).bottom,
                        ),
                      ],
                    ),
                  ),
                ),
                if (state.saving || state.load == TodoLoad.loading)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      backgroundColor: Colors.transparent,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _body(TodoState state) {
    if (state.load == TodoLoad.loading) return const _Skeleton();
    if (state.load == TodoLoad.error || state.board == null) {
      return SingleChildScrollView(
        child: Column(
          children: [
            TodoEmpty(
              icon: Icons.cloud_off_rounded,
              title: 'Не удалось загрузить доску задач',
              text: state.loadError,
            ),
            FilledButton.tonal(
              onPressed: _cubit.load,
              child: const Text('Повторить'),
            ),
          ],
        ),
      );
    }
    return TodoBoardView(
      key: ValueKey(state.board!.id),
      state: state,
      files: widget.files,
    );
  }

  Widget _toolbar(TodoState state) {
    final scheme = context.todoScheme;
    Widget panel(Widget child) => Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: SizedBox(height: 40, child: child),
    );
    if (_searching) return panel(_searchField(scheme));
    final actions = panel(_actions(state, scheme));
    if (widget.onBack == null) return actions;
    return Row(
      children: [
        panel(
          _ToolButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Назад',
            onTap: widget.onBack,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: actions),
      ],
    );
  }

  Widget _searchField(ColorScheme scheme) => TextField(
    controller: _search,
    autofocus: true,
    onChanged: _cubit.setSearch,
    textInputAction: TextInputAction.search,
    textAlignVertical: TextAlignVertical.center,
    style: TextStyle(fontSize: 14, color: scheme.onSurface),
    decoration: InputDecoration(
      hintText: 'Поиск задач...',
      isDense: true,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: EdgeInsets.zero,
      prefixIcon: const AppIcon(Icons.search_rounded, size: 20),
      suffixIcon: IconButton(
        tooltip: 'Закрыть поиск',
        onPressed: _closeSearch,
        icon: const AppIcon(Icons.close_rounded, size: 20),
      ),
    ),
  );

  Widget _actions(TodoState state, ColorScheme scheme) {
    final board = state.board;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Tooltip(
              message: 'Выбрать другую доску',
              child: InkWell(
                onTap: () => showTodoBoards(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(
                    height: 40,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            board == null ? 'Доски' : _title(board),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        AppIcon(
                          Icons.expand_more_rounded,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        _ToolButton(
          icon: Icons.search_rounded,
          tooltip: 'Поиск задач',
          onTap: board == null ? null : () => setState(() => _searching = true),
        ),
        _ToolButton(
          icon: Icons.calendar_month_outlined,
          tooltip: 'Планировщик',
          onTap: () => showTodoPlanner(context),
        ),
        _ToolButton(
          icon: Icons.more_horiz_rounded,
          tooltip: 'Дополнительно',
          badge: state.invites.length,
          onTap: () => _menu(state),
        ),
        const SizedBox(width: 2),
      ],
    );
  }
}

class _StatusBarShade extends StatelessWidget {
  const _StatusBarShade();

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).top;
    if (inset == 0) return const SizedBox.shrink();
    final height = inset + 32;
    final color = context.todoScheme.surfaceContainerLow;
    return Positioned(
      key: const ValueKey('todo-status-shade'),
      top: 0,
      left: 0,
      right: 0,
      height: height,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, inset / height, 1],
              colors: [
                color.withValues(alpha: 0.88),
                color.withValues(alpha: 0.72),
                color.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 40,
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: tooltip,
        onPressed: onTap,
        color: context.todoScheme.onSurfaceVariant,
        icon: Badge.count(
          count: badge,
          isLabelVisible: badge > 0,
          child: AppIcon(icon, size: 20),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.text,
    this.action,
    this.onTap,
    this.error = false,
  });

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onTap;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final accent = error ? scheme.error : scheme.primary;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      constraints: const BoxConstraints(minHeight: 40),
      decoration: BoxDecoration(
        color: Color.alphaBlend(accent.withValues(alpha: 0.08), scheme.surface),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          AppIcon(icon, size: 18, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onTap,
              style: TextButton.styleFrom(
                foregroundColor: accent,
                visualDensity: VisualDensity.compact,
              ),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    Widget block(double height) => Container(
      height: height,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
      ),
    );
    return ListView.separated(
      key: const ValueKey('todo-skeleton'),
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(PageInsets.gutterOf(context), 12, 16, 12),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (_, i) => Align(
        alignment: Alignment.topCenter,
        child: Container(
          width: todoColumnWidth,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              block(20),
              for (var n = 0; n < 3 - i; n++) block(n.isEven ? 64 : 48),
            ],
          ),
        ),
      ),
    );
  }
}
