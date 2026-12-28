import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/files/file_device.dart';
import '../../../../core/files/file_preview_page.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';
import '../bloc/hub_task_cubit.dart';
import '../hub_ui.dart';
import '../pages/hub_archive_page.dart';
import 'hub_task_sections.dart';

enum _Tab {
  details('Детали'),
  files('Файлы'),
  chat('Чат'),
  history('История');

  const _Tab(this.label);

  final String label;
}

enum _Menu { move, remind, important, archive }

enum _CheckMenu { note, file, rename, delete }

class HubTaskSheet extends StatefulWidget {
  const HubTaskSheet({
    super.key,
    required this.repository,
    required this.device,
    required this.user,
    required this.columns,
    required this.teams,
  });

  final HubRepository repository;
  final FileDevice device;
  final User? user;
  final List<HubColumn> columns;
  final List<HubTeam> teams;

  @override
  State<HubTaskSheet> createState() => _HubTaskSheetState();
}

class _HubTaskSheetState extends State<HubTaskSheet> {
  final _comment = TextEditingController();
  final _check = TextEditingController();
  late final _mates = hubMates(widget.teams);
  _Tab _tab = _Tab.details;
  List<HubLocalFile> _attached = const [];
  String? _error;
  String? _note;

  HubTaskCubit get _cubit => context.read();

  HubTask get _task => _cubit.state.task;

  int? get _me => widget.user?.id;

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  @override
  void dispose() {
    _comment.dispose();
    _check.dispose();
    super.dispose();
  }

  void _say({String? error, String? note}) {
    if (!mounted) return;
    setState(() {
      _error = error;
      _note = note;
    });
  }

  Future<bool> _run(Future<String?> action, {String? note}) async {
    _say();
    final error = await action;
    _say(error: error, note: error == null ? note : null);
    return error == null && mounted;
  }

  Future<void> _patch(HubPatch patch) => _run(_cubit.patch(patch));

  Future<void> _act(HubAction action) async {
    final state = _cubit.state;
    final task = state.task;
    final label = hubActionLabel(action, state.actions);
    var comment = '';
    int? userId;
    switch (action) {
      case HubAction.returned:
        final text = await showAppTextPromptSheet(
          context: context,
          title: label,
          message: hubActionHint(action, task, state.actions),
          confirmLabel: 'Вернуть',
          hint: 'Что нужно исправить',
          required: true,
          maxLength: hubTextLimit,
        );
        if (text == null) return;
        comment = text.trim();
      case HubAction.submit when task.reviewers.isEmpty:
      case HubAction.reassign:
        final leaving = hubLeaving(task, _me);
        final reassign = action == HubAction.reassign;
        final person = await pickHubPerson(
          context,
          title: reassign ? 'Новый исполнитель' : 'Кто проверит',
          subtitle: hubActionHint(action, task, state.actions),
          people: [
            for (final person in _mates)
              if (!reassign ||
                  (person.id != leaving && !isHubAssignee(task, person.id)))
                person,
          ],
        );
        if (person == null) return;
        userId = person.id;
      case HubAction.approve || HubAction.complete:
        final ok = await showAppConfirmSheet(
          context: context,
          title: '$label?',
          message: hubActionHint(action, task, state.actions),
          confirmLabel: action == HubAction.approve ? 'Утвердить' : 'Завершить',
          icon: Icons.verified_outlined,
        );
        if (!ok) return;
      case HubAction.take || HubAction.submit:
        break;
    }
    if (!mounted) return;
    await _run(_cubit.act(action, comment: comment, userId: userId));
    if (!mounted || _error != null) return;
    if (action == HubAction.approve && hubInReview(_task)) {
      _say(
        note: 'Ваше решение учтено — работу должны принять все проверяющие.',
      );
    }
  }

  Future<void> _menu() async {
    final state = _cubit.state;
    final task = state.task;
    final main = hubMainAction(state.actions);
    final reminder = hubReminder(task, _me);
    final moves = hubMoves(task, widget.columns);
    final picked = await showAppActionSheet<Object>(
      context: context,
      title: 'Действия с задачей',
      caption: '',
      subtitle: task.title,
      icon: Icons.task_alt_rounded,
      actions: [
        for (final action in state.actions)
          if (action != main)
            AppSheetActionItem(
              value: action,
              icon: switch (action) {
                HubAction.take => Icons.play_arrow_rounded,
                HubAction.submit => Icons.send_outlined,
                HubAction.returned => Icons.undo_rounded,
                HubAction.approve => Icons.verified_outlined,
                HubAction.complete => Icons.task_alt_rounded,
                HubAction.reassign => Icons.swap_horiz_rounded,
              },
              label: hubActionLabel(action, state.actions),
            ),
        if (moves.isNotEmpty)
          AppSheetActionItem(
            value: _Menu.move,
            icon: Icons.view_kanban_outlined,
            label: 'Переместить в колонку',
            hint: hubColumnLabel(hubColumnOf(task), widget.columns),
          ),
        if (reminder != null)
          AppSheetActionItem(
            value: _Menu.remind,
            icon: Icons.notifications_outlined,
            label: reminder.reviewer
                ? 'Напомнить проверяющему'
                : 'Напомнить ответственному',
          ),
        AppSheetActionItem(
          value: _Menu.important,
          icon: task.important ? Icons.star_rounded : Icons.star_border_rounded,
          label: task.important ? 'Снять отметку «Важная»' : 'Отметить важной',
        ),
        AppSheetActionItem(
          value: _Menu.archive,
          icon: task.archived
              ? Icons.unarchive_outlined
              : Icons.archive_outlined,
          label: task.archived ? 'Вернуть из архива' : 'В архив',
        ),
      ],
    );
    if (picked == null || !mounted) return;
    switch (picked) {
      case final HubAction action:
        await _act(action);
      case _Menu.move:
        await _move(moves);
      case _Menu.remind:
        await _run(_cubit.remind(), note: 'Напоминание отправлено');
      case _Menu.important:
        await _patch(HubFlagsPatch(important: !task.important));
      case _Menu.archive:
        await _archive(task);
    }
  }

  Future<void> _move(List<HubColumn> moves) async {
    final column = await showAppActionSheet<String>(
      context: context,
      title: 'Переместить в колонку',
      caption: '',
      icon: Icons.view_kanban_outlined,
      actions: [
        for (final column in moves)
          AppSheetActionItem(
            value: column.id,
            icon: Icons.view_kanban_outlined,
            label: column.label,
          ),
      ],
    );
    if (column != null && mounted) await _patch(HubMovePatch(column));
  }

  Future<void> _archive(HubTask task) async {
    if (!task.archived) {
      final ok = await showAppConfirmSheet(
        context: context,
        title: 'Убрать в архив?',
        message: 'Задача пропадёт с доски у всех. Вернуть её можно из архива.',
        confirmLabel: 'В архив',
        icon: Icons.archive_outlined,
      );
      if (!ok || !mounted) return;
    }
    await _patch(HubFlagsPatch(archived: !task.archived));
  }

  Future<String?> _ask(
    String title, {
    String initial = '',
    int limit = hubTextLimit,
    bool required = true,
  }) async {
    final text = await showAppTextPromptSheet(
      context: context,
      title: title,
      caption: '',
      confirmLabel: 'Сохранить',
      hint: title,
      initialValue: initial,
      required: required,
      maxLength: limit,
    );
    return text == null || !mounted || text.trim() == initial
        ? null
        : text.trim();
  }

  Future<void> _editTitle() async {
    final text = await _ask(
      'Название задачи',
      initial: _task.title,
      limit: hubTitleLimit,
    );
    if (text != null) await _patch(HubTextPatch(title: text));
  }

  Future<void> _editInstructions() async {
    final text = await _ask(
      'Инструкции',
      initial: _task.instructions,
      required: false,
    );
    if (text != null) await _patch(HubTextPatch(instructions: text));
  }

  Future<void> _editMatter() async {
    _say();
    try {
      final matters = await widget.repository.matters();
      if (!mounted) return;
      final matter = await pickHubMatter(context, matters);
      if (matter != null && mounted) await _patch(HubMatterPatch(matter));
    } catch (e) {
      _say(error: userErrorText(e));
    }
  }

  Future<void> _editPriority() async {
    final priority = await pickHubPriority(context, _task.priority);
    if (priority != null && priority != _task.priority && mounted) {
      await _patch(HubFlagsPatch(priority: priority));
    }
  }

  Future<void> _editDate(HubDate kind, DateTime? current) async {
    final day = await pickHubDate(context, current, title: kind.label);
    if (day != null && day != current && mounted) {
      await _patch(HubDatePatch(kind, day));
    }
  }

  bool _same(Iterable<int> a, Iterable<int> b) =>
      a.length == b.length && a.toSet().containsAll(b);

  Future<void> _editAssignees() async {
    final current = _task.assignees;
    final people = await pickHubPeople(
      context,
      title: 'Ответственные',
      people: _mates,
      selected: current,
      required: true,
    );
    if (people == null || !mounted) return;
    if (_same(people.map((e) => e.id), current.map((e) => e.id))) return;
    await _patch(HubAssigneesPatch(people));
  }

  HubPerson _person(int id) =>
      _mates.where((person) => person.id == id).firstOrNull ??
      HubPerson(id: id, name: hubPersonName(id, _mates));

  Future<void> _editReviewers() async {
    final current = [for (final row in _task.reviewers) row.id];
    final people = await pickHubPeople(
      context,
      title: 'Проверяющие',
      people: _mates,
      selected: [for (final id in current) _person(id)],
    );
    if (people == null || !mounted) return;
    final ids = [for (final person in people) person.id];
    if (!_same(ids, current)) await _patch(HubReviewersPatch(ids));
  }

  Future<List<HubLocalFile>> _pick() async {
    _say();
    final picked = await pickLocalFiles(
      context,
      widget.device,
      several: true,
      problem: hubFileProblem,
    );
    _say(error: picked.error);
    return mounted ? picked.files : const [];
  }

  Future<void> _upload({String checkId = ''}) async {
    final files = await _pick();
    if (files.isEmpty) return;
    if (await _run(_cubit.upload(files, checkId: checkId))) {
      final notes = _cubit.state.detail.uploadNotes;
      if (notes.isNotEmpty) _say(note: notes.join('\n'));
    }
  }

  Future<void> _attach() async {
    final files = await _pick();
    if (files.isNotEmpty) setState(() => _attached = [..._attached, ...files]);
  }

  Future<void> _send() async {
    final text = _comment.text.trim();
    final files = _attached;
    if (text.isEmpty && files.isEmpty) return;
    _say();
    final result = await _cubit.comment(
      text.isEmpty ? files.first.name : text,
      files,
    );
    if (!mounted) return;
    if (result.sent) {
      _comment.clear();
      setState(() => _attached = const []);
    }
    _say(error: result.error);
  }

  Future<HubContent?> _content(HubFile file) async {
    _say();
    final result = await _cubit.open(file);
    _say(error: result.error);
    return mounted ? result.content : null;
  }

  Future<void> _open(HubFile file) async {
    if (isHubArchive(file.name)) {
      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          builder: (_) => HubArchivePage(
            repository: widget.repository,
            device: widget.device,
            taskId: _task.id,
            file: file,
          ),
        ),
      );
      return;
    }
    final content = await _content(file);
    if (content == null || !mounted) return;
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            FilePreviewPage(content: content, device: widget.device),
      ),
    );
  }

  Future<void> _save(HubFile file) async {
    final content = await _content(file);
    if (content == null) return;
    try {
      await widget.device.save(content);
    } catch (_) {
      _say(error: 'Не удалось сохранить файл');
    }
  }

  Future<void> _deleteFile(HubFile file) async {
    final ok = await showAppConfirmSheet(
      context: context,
      title: 'Удалить файл?',
      message: '«${file.name}» пропадёт из задачи. Вернуть его нельзя.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (ok && mounted) await _run(_cubit.deleteFile(file));
  }

  Future<void> _addCheck() async {
    final text = _check.text.trim();
    if (text.isEmpty) return;
    if (await _run(_cubit.addCheck(text))) _check.clear();
  }

  Future<void> _checkMenu(HubCheck check) async {
    final picked = await showAppActionSheet<_CheckMenu>(
      context: context,
      title: check.label,
      caption: '',
      icon: Icons.checklist_rounded,
      actions: const [
        AppSheetActionItem(
          value: _CheckMenu.note,
          icon: Icons.edit_note_rounded,
          label: 'Добавить заметку',
        ),
        AppSheetActionItem(
          value: _CheckMenu.file,
          icon: Icons.attach_file_rounded,
          label: 'Добавить файл',
        ),
        AppSheetActionItem(
          value: _CheckMenu.rename,
          icon: Icons.edit_outlined,
          label: 'Изменить текст',
        ),
        AppSheetActionItem(
          value: _CheckMenu.delete,
          icon: Icons.delete_outline_rounded,
          label: 'Удалить пункт',
          danger: true,
        ),
      ],
    );
    if (picked == null || !mounted) return;
    switch (picked) {
      case _CheckMenu.note:
        final text = await _ask('Заметка');
        if (text != null) await _run(_cubit.addNote(check, text));
      case _CheckMenu.file:
        await _upload(checkId: check.id);
      case _CheckMenu.rename:
        final text = await _ask(
          'Текст пункта',
          initial: check.label,
          limit: hubTitleLimit,
        );
        if (text != null) await _run(_cubit.renameCheck(check, text));
      case _CheckMenu.delete:
        await _run(_cubit.deleteCheck(check));
    }
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<HubTaskCubit, HubTaskState>(
    builder: (context, state) {
      final task = state.task;
      final column = hubColumnOf(task);
      final main = hubMainAction(state.actions);
      final scheme = Theme.of(context).colorScheme;
      return AppSheetLayout(
        bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        header: AppSheetHeader(
          icon: Icons.task_alt_rounded,
          caption: 'Задача',
          title: task.project.isEmpty ? 'Без проекта' : task.project,
          trailing: IconButton(
            tooltip: 'Действия с задачей',
            onPressed: state.busy == null ? _menu : null,
            icon: const AppIcon(Icons.more_horiz_rounded),
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.error case final error?)
              AppErrorBanner(error, onRetry: _cubit.load),
            Semantics(
              button: true,
              hint: 'Изменить название',
              child: InkWell(
                onTap: state.busy == null ? _editTitle : null,
                borderRadius: BorderRadius.circular(8),
                child: Text(
                  task.title,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                AppTag(
                  label: hubColumnLabel(column, widget.columns),
                  color: hubColumnColor(column),
                  dot: true,
                ),
                if (task.important)
                  const AppTag(
                    label: 'Важная',
                    color: hubAmber,
                    icon: Icons.star_rounded,
                  ),
                if (task.archived)
                  const AppTag(
                    label: 'В архиве',
                    color: hubGray,
                    icon: Icons.archive_outlined,
                  ),
              ],
            ),
            if (main != null) ...[
              const SizedBox(height: 10),
              AppHint(hubActionHint(main, task, state.actions)),
            ],
            const SizedBox(height: 14),
            AppSegmentedControl<_Tab>(
              showSelectedIcon: false,
              segments: [
                for (final tab in _Tab.values)
                  ButtonSegment(
                    value: tab,
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tab.label, maxLines: 1),
                    ),
                  ),
              ],
              selected: {_tab},
              onSelectionChanged: (value) => setState(() => _tab = value.first),
            ),
            const SizedBox(height: 14),
            if (_tab != _Tab.details && !state.loaded)
              if (state.loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: AppSpinner()),
                )
              else
                const SizedBox.shrink()
            else
              ...switch (_tab) {
                _Tab.details => _details(state),
                _Tab.files => _files(state),
                _Tab.chat => _chat(state),
                _Tab.history => _history(state),
              },
          ],
        ),
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error case final error?) AppErrorBanner(error),
            if (_note case final note?)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppHint(note),
              ),
            _footer(state, main),
          ],
        ),
      );
    },
  );

  Widget _footer(HubTaskState state, HubAction? main) {
    if (main == null) return const AppSheetCancelButton(label: 'Закрыть');
    final review = main == HubAction.approve;
    return AppSheetFooterButtons(
      primaryLabel: main == HubAction.complete
          ? 'Завершить'
          : hubActionLabel(main, state.actions),
      onPrimary: state.busy == null ? () => _act(main) : null,
      secondaryLabel: review ? 'Вернуть' : 'Закрыть',
      onSecondary: review
          ? () {
              if (_cubit.state.busy == null) _act(HubAction.returned);
            }
          : null,
      busy: state.busy == hubBusyAction,
      primaryFlex: 2,
    );
  }

  Widget _date(HubTaskState state, HubDate kind, DateTime? day) {
    final idle = state.busy == null;
    final now = DateTime.now();
    final finished = hubFinished(state.task);
    return HubFieldRow(
      label: kind.label,
      icon: Icons.event_outlined,
      value: day == null
          ? 'Не указан'
          : finished
          ? hubDate(day)
          : '${hubDate(day)} · ${hubDueText(day, now)}',
      color: day != null && !finished && hubDaysLeft(day, now) < 0
          ? context.readableInk(hubRed)
          : null,
      onTap: idle ? () => _editDate(kind, day) : null,
      onClear: idle && day != null
          ? () => _patch(HubDatePatch(kind, null))
          : null,
    );
  }

  List<Widget> _details(HubTaskState state) {
    final task = state.task;
    final idle = state.busy == null;
    return [
      if (state.busy == hubBusyEdit)
        const LinearProgressIndicator(minHeight: 2),
      HubFieldRow(
        label: 'Ответственные',
        icon: Icons.person_outline_rounded,
        value: task.assignees.isEmpty
            ? 'Не выбраны'
            : [
                for (final person in task.assignees)
                  hubPersonName(person.id, _mates, known: person.name),
              ].join(', '),
        onTap: idle ? _editAssignees : null,
      ),
      HubFieldRow(
        label: 'Проверяющие',
        icon: Icons.how_to_reg_outlined,
        value: task.reviewers.isEmpty
            ? 'Не выбраны'
            : [
                for (final row in task.reviewers)
                  '${hubPersonName(row.id, _mates)}'
                      '${row.approved ? ' (принято)' : ''}',
              ].join(', '),
        onTap: idle ? _editReviewers : null,
      ),
      _date(state, HubDate.internal, task.internalOn),
      _date(state, HubDate.review, task.reviewOn),
      _date(state, HubDate.client, task.dueOn),
      HubFieldRow(
        label: 'Приоритет',
        icon: Icons.flag_outlined,
        value: task.priority.label,
        onTap: idle ? _editPriority : null,
      ),
      HubFieldRow(
        label: 'Проект',
        icon: Icons.work_outline_rounded,
        value: task.project.isEmpty ? 'Не выбран' : task.project,
        onTap: idle ? _editMatter : null,
      ),
      HubFieldRow(
        label: 'Инструкции',
        icon: Icons.edit_note_rounded,
        value: task.instructions.isEmpty ? 'Нет' : task.instructions,
        maxLines: 100,
        onTap: idle ? _editInstructions : null,
      ),
      const SizedBox(height: 14),
      AppSectionTitle(
        task.checkTotal == 0 && state.detail.checks.isEmpty
            ? 'Чек-лист'
            : 'Чек-лист (${_progress(state)})',
      ),
      if (!state.loaded && state.loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Center(child: AppSpinner()),
        ),
      for (final check in state.detail.checks)
        HubCheckTile(
          key: ValueKey('hub-check-${check.id}'),
          check: check,
          enabled: idle,
          onToggle: () => _run(_cubit.toggleCheck(check)),
          onMore: () => _checkMenu(check),
          onDeleteNote: (note) => _run(_cubit.deleteNote(check, note)),
          files: [
            for (final file in state.detail.files)
              if (file.checkId == check.id) _file(state, file),
          ],
        ),
      const SizedBox(height: 6),
      AppTextField(
        key: const ValueKey('hub-check-text'),
        controller: _check,
        hint: 'Новый пункт',
        maxLength: hubTitleLimit,
        suffix: IconButton(
          tooltip: 'Добавить пункт',
          onPressed: idle ? _addCheck : null,
          icon: const AppIcon(Icons.add_rounded, size: 20),
        ),
      ),
    ];
  }

  String _progress(HubTaskState state) {
    final checks = state.detail.checks;
    if (!state.loaded) {
      return '${state.task.checkDone} из ${state.task.checkTotal}';
    }
    return '${checks.where((check) => check.done).length} из ${checks.length}';
  }

  Widget _file(HubTaskState state, HubFile file, {bool delete = false}) =>
      HubFileRow(
        file: file,
        state: state,
        onOpen: _open,
        onSave: _save,
        onDelete: delete ? _deleteFile : null,
      );

  List<Widget> _files(HubTaskState state) {
    final files = [
      for (final file in state.detail.files)
        if (file.checkId.isEmpty && file.commentId.isEmpty) file,
    ];
    return [
      if (files.isEmpty) const AppHint('Файлов пока нет'),
      for (final file in files) _file(state, file, delete: true),
      const SizedBox(height: 10),
      AppPickerField(
        value: null,
        placeholder: state.busy == hubBusyUpload
            ? 'Загрузка…'
            : 'Добавить файлы',
        leading: Icons.attach_file_rounded,
        icon: Icons.add_rounded,
        onTap: () {
          if (_cubit.state.busy == null) _upload();
        },
      ),
      const SizedBox(height: 6),
      const AppHint('До 15 МБ, архивы — до 50 МБ. Архив будет распакован.'),
    ];
  }

  List<Widget> _chat(HubTaskState state) {
    final comments = state.detail.comments;
    final idle = state.busy == null;
    return [
      if (comments.isEmpty) const AppHint('Пока никто не писал'),
      for (final comment in comments)
        HubCommentTile(
          key: ValueKey('hub-comment-${comment.id}'),
          comment: comment,
          mine: comment.authorId != null && comment.authorId == _me,
          files: [
            for (final file in state.detail.files)
              if (file.commentId == comment.id) _file(state, file),
          ],
        ),
      const SizedBox(height: 6),
      for (final (index, file) in _attached.indexed)
        Row(
          children: [
            Expanded(
              child: Text(
                file.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Убрать файл',
              onPressed: () => setState(
                () => _attached = [
                  for (final (i, row) in _attached.indexed)
                    if (i != index) row,
                ],
              ),
              icon: const AppIcon(Icons.close_rounded, size: 18),
            ),
          ],
        ),
      AppTextField(
        key: const ValueKey('hub-comment-text'),
        controller: _comment,
        hint: 'Написать сообщение',
        maxLength: hubTextLimit,
        lines: 2,
        suffix: state.busy == hubBusyComment
            ? const Center(
                widthFactor: 1,
                heightFactor: 1,
                child: SizedBox.square(
                  dimension: 18,
                  child: AppSpinner(strokeWidth: 2),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Прикрепить файлы',
                    onPressed: idle ? _attach : null,
                    icon: const AppIcon(Icons.attach_file_rounded, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Отправить сообщение',
                    onPressed: idle ? _send : null,
                    icon: AppIcon(
                      Icons.send_rounded,
                      size: 20,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
      ),
    ];
  }

  List<Widget> _history(HubTaskState state) => [
    if (state.detail.history.isEmpty) const AppHint('Событий пока нет'),
    for (final event in state.detail.history)
      HubEventTile(key: ValueKey('hub-event-${event.id}'), event: event),
  ];
}
