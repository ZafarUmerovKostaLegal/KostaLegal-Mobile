import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/corr_logic.dart';
import '../../domain/corr_models.dart';
import '../../domain/corr_repository.dart';
import '../bloc/corr_card_cubit.dart';
import '../../../../core/files/file_device.dart';
import '../corr_ui.dart';
import '../../../../core/files/file_preview_page.dart';
import 'corr_tile.dart';

enum _Manage { archive, delete }

class CorrCardSheet extends StatefulWidget {
  const CorrCardSheet({
    super.key,
    required this.repository,
    required this.device,
    required this.user,
    required this.onArchive,
    required this.onDelete,
    this.error,
  });

  final CorrRepository repository;
  final FileDevice device;
  final User? user;
  final Future<String?> Function(CorrDocument document) onArchive;
  final Future<String?> Function(CorrDocument document) onDelete;
  final String? error;

  @override
  State<CorrCardSheet> createState() => _CorrCardSheetState();
}

class _CorrCardSheetState extends State<CorrCardSheet> {
  final _comment = TextEditingController();
  late String? _error = widget.error;
  bool _picking = false;

  CorrCardCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _report(String? error) {
    if (mounted) setState(() => _error = error);
  }

  Future<void> _run(Future<String?> action) async {
    _report(null);
    _report(await action);
  }

  Future<void> _approve() async {
    final ok = await showAppConfirmSheet(
      context: context,
      title: 'Подтвердить письмо?',
      message: 'Документ получит номер в реестре исходящих.',
      confirmLabel: 'Подтвердить',
      icon: Icons.verified_outlined,
    );
    if (ok && mounted) await _run(_cubit.approve());
  }

  Future<void> _reject() async {
    final reason = await showAppTextPromptSheet(
      context: context,
      title: 'Отклонить письмо?',
      message: 'Автор получит уведомление с вашим комментарием.',
      confirmLabel: 'Отклонить',
      hint: 'Что нужно исправить',
      danger: true,
      required: true,
      maxLength: corrCommentLimit,
    );
    if (reason != null && mounted) await _run(_cubit.reject(reason.trim()));
  }

  Future<void> _acknowledge() async {
    final ok = await showAppConfirmSheet(
      context: context,
      title: 'Отметить полученным?',
      message: 'Письмо пропадёт из очереди «Нужно посмотреть».',
      confirmLabel: 'Отметить',
      icon: Icons.mark_email_read_outlined,
    );
    if (ok && mounted) await _run(_cubit.acknowledge());
  }

  Future<void> _submit() async {
    if (_picking) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    List<CorrPerson>? partners;
    try {
      partners = await widget.repository.partners();
    } catch (e) {
      _report(userErrorText(e));
    }
    if (!mounted) return;
    setState(() => _picking = false);
    if (partners == null) return;
    final partner = await pickCorrPerson(
      context,
      title: 'Кому на согласование',
      people: partners,
    );
    if (partner != null && mounted) await _run(_cubit.submit(partner));
  }

  Future<void> _attach({required bool signed}) async {
    final picked = await pickCorrFiles(context, widget.device, signed: signed);
    if (!mounted) return;
    _report(picked.error);
    final file = picked.files.firstOrNull;
    if (file == null) return;
    await _run(signed ? _cubit.sign(file) : _cubit.upload(file));
  }

  Future<void> _open(CorrFile file) async {
    _report(null);
    final result = await _cubit.open(file, preview: true);
    if (!mounted) return;
    _report(result.error);
    final content = result.content;
    if (content == null) return;
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            FilePreviewPage(content: content, device: widget.device),
      ),
    );
  }

  Future<void> _save(CorrFile file) async {
    _report(null);
    final result = await _cubit.open(file, preview: false);
    if (!mounted) return;
    _report(result.error);
    final content = result.content;
    if (content == null) return;
    try {
      await widget.device.save(content);
    } catch (_) {
      _report('Не удалось сохранить файл');
    }
  }

  Future<void> _send() async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    _report(null);
    final error = await _cubit.comment(text);
    if (!mounted) return;
    if (error == null) _comment.clear();
    _report(error);
  }

  Future<void> _manage(CorrDocument document) async {
    final action = await showAppActionSheet<_Manage>(
      context: context,
      title: corrNumber(document),
      subtitle: document.subject,
      actions: const [
        AppSheetActionItem(
          value: _Manage.archive,
          icon: Icons.archive_outlined,
          label: 'В архив',
        ),
        AppSheetActionItem(
          value: _Manage.delete,
          icon: Icons.delete_outline_rounded,
          label: 'Удалить',
          danger: true,
        ),
      ],
    );
    if (action == null || !mounted) return;
    final delete = action == _Manage.delete;
    final ok = await showAppConfirmSheet(
      context: context,
      title: delete ? 'Удалить документ?' : 'Убрать в архив?',
      message: delete
          ? 'Документ пропадёт вместе с файлами. Вернуть его нельзя.'
          : 'Документ пропадёт из реестра, изменить его будет нельзя.',
      confirmLabel: delete ? 'Удалить' : 'В архив',
      icon: delete ? Icons.delete_outline_rounded : Icons.archive_outlined,
      danger: delete,
    );
    if (!ok || !mounted) return;
    _report(null);
    final error = await (delete ? widget.onDelete : widget.onArchive)(document);
    if (!mounted) return;
    if (error != null) {
      _report(error);
      return;
    }
    Navigator.pop(context, delete ? 'Документ удалён' : 'Документ в архиве');
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<CorrCardCubit, CorrCardState>(
        builder: (context, state) {
          final document = state.document;
          return AppSheetLayout(
            bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            header: AppSheetHeader(
              icon: document.incoming
                  ? Icons.inbox_outlined
                  : Icons.send_outlined,
              caption: document.incoming ? 'Входящее' : 'Исходящее',
              title: corrNumber(document),
              trailing: canManageCorr(widget.user)
                  ? IconButton(
                      tooltip: 'Действия с документом',
                      onPressed: state.busy ? null : () => _manage(document),
                      icon: const AppIcon(Icons.more_horiz_rounded),
                    )
                  : null,
            ),
            body: _body(context, state),
            footer: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error case final error?) AppErrorBanner(error),
                _footer(state),
              ],
            ),
          );
        },
      );

  Widget _footer(CorrCardState state) {
    final document = state.document;
    final user = widget.user;
    AppSheetFooterButtons one(
      String label,
      VoidCallback onPressed,
      CorrAction action,
    ) => AppSheetFooterButtons(
      primaryLabel: label,
      onPrimary: state.busy ? null : onPressed,
      secondaryLabel: 'Закрыть',
      busy: state.action == action,
      primaryFlex: 2,
    );
    if (canReviewCorr(document, user)) {
      return AppSheetFooterButtons(
        primaryLabel: 'Подтвердить',
        onPrimary: state.busy ? null : _approve,
        secondaryLabel: 'Отклонить',
        onSecondary: state.busy ? () {} : _reject,
        busy: state.action == CorrAction.review,
      );
    }
    if (canAcknowledgeCorr(document, user)) {
      return one('Письмо получено', _acknowledge, CorrAction.acknowledge);
    }
    if (canSubmitCorr(document, user)) {
      return AppSheetFooterButtons(
        primaryLabel: 'На согласование',
        onPrimary: state.busy ? null : _submit,
        secondaryLabel: 'Закрыть',
        busy: _picking || state.action == CorrAction.submit,
        primaryFlex: 2,
      );
    }
    if (canSignCorr(document, user)) {
      return one(
        'Загрузить скан',
        () => _attach(signed: true),
        CorrAction.sign,
      );
    }
    return const AppSheetCancelButton(label: 'Закрыть');
  }

  Widget _body(BuildContext context, CorrCardState state) {
    final document = state.document;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.error case final error?)
          AppErrorBanner(error, onRetry: _cubit.loadDocument),
        Text(
          document.subject.isEmpty ? 'Без темы' : document.subject,
          style: TextStyle(
            fontSize: 17,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            CorrStatusTag(document.status),
            AppTag(label: document.type.label, color: const Color(0xFF64748B)),
          ],
        ),
        const SizedBox(height: 14),
        _Detail(
          corrCounterpartyLabel(document.direction),
          document.counterparty,
        ),
        _Detail('Партнёр', document.partner?.name ?? ''),
        _Detail('Ответственный', document.responsible?.name ?? ''),
        _Detail(
          'Дата регистрации',
          document.registeredAt == null
              ? ''
              : corrMoment(document.registeredAt),
        ),
        _Detail('Комментарий', document.note),
        _Detail('Причина отказа', document.rejection, error: true),
        if (canSignCorr(document, widget.user)) ...[
          const SizedBox(height: 4),
          const AppHint(
            'Скачайте письмо, распечатайте, подпишите и загрузите '
            'скан или фото. После этого документ будет завершён.',
          ),
          const SizedBox(height: 10),
        ],
        const AppSectionTitle('Файлы'),
        if (state.loading && document.files.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: AppSpinner()),
          )
        else if (document.files.isEmpty && state.error == null)
          const AppHint('Файлов нет'),
        for (final file in document.files)
          CorrFileRow(
            key: ValueKey('corr-file-${file.id}'),
            file: file,
            busy: state.fileId == file.id,
            onOpen: state.busy ? null : () => _open(file),
            onSave: state.busy ? null : () => _save(file),
          ),
        if (canSubmitCorr(document, widget.user))
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: state.busy ? null : () => _attach(signed: false),
              icon: const AppIcon(Icons.attach_file_rounded, size: 18),
              label: Text(
                state.action == CorrAction.upload
                    ? 'Загрузка…'
                    : 'Добавить файл',
              ),
            ),
          ),
        const SizedBox(height: 14),
        AppSectionTitle(
          state.comments.isEmpty
              ? 'Комментарии'
              : 'Комментарии (${state.comments.length})',
        ),
        if (state.commentsError case final error?)
          AppErrorBanner(error, onRetry: _cubit.loadComments)
        else if (state.commentsLoading && state.comments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: AppSpinner()),
          )
        else if (state.comments.isEmpty)
          const AppHint('Пока никто не писал'),
        for (final comment in state.comments)
          _CommentTile(comment, mine: comment.authorId == widget.user?.id),
        const SizedBox(height: 10),
        AppTextField(
          key: const ValueKey('corr-comment'),
          controller: _comment,
          hint: 'Написать комментарий',
          maxLength: corrCommentLimit,
          lines: 2,
          suffix: state.action == CorrAction.comment
              ? const Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: SizedBox.square(
                    dimension: 18,
                    child: AppSpinner(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  tooltip: 'Отправить комментарий',
                  onPressed: state.busy ? null : _send,
                  icon: AppIcon(
                    Icons.send_rounded,
                    size: 20,
                    color: scheme.primary,
                  ),
                ),
        ),
      ],
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value, {this.error = false});

  final String label;
  final String value;
  final bool error;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppHint(label),
          Text(
            value,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: error ? scheme.error : scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile(this.comment, {required this.mine});

  final CorrComment comment;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: mine
            ? scheme.primary.withValues(alpha: 0.08)
            : scheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppHint(
            '${mine ? 'Вы' : comment.author} · ${corrMoment(comment.createdAt)}',
          ),
          const SizedBox(height: 4),
          Text(
            comment.text,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.4,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
