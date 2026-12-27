import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../tt_report_ui.dart';

Future<void> showTtReportComments(
  BuildContext context, {
  required TtPartnerConfirmation item,
  required TtReportsRepository reports,
  required TtPeople people,
  required int? viewerId,
  required ValueChanged<List<TtReportComment>> onChanged,
}) => showAppSheet<void>(
  context: context,
  expand: true,
  builder: (_) => TtReportCommentsSheet(
    item: item,
    reports: reports,
    people: people,
    viewerId: viewerId,
    onChanged: onChanged,
  ),
);

class TtReportCommentsSheet extends StatefulWidget {
  const TtReportCommentsSheet({
    super.key,
    required this.item,
    required this.reports,
    required this.people,
    required this.viewerId,
    required this.onChanged,
  });

  final TtPartnerConfirmation item;
  final TtReportsRepository reports;
  final TtPeople people;
  final int? viewerId;
  final ValueChanged<List<TtReportComment>> onChanged;

  @override
  State<TtReportCommentsSheet> createState() => _TtReportCommentsSheetState();
}

class _TtReportCommentsSheetState extends State<TtReportCommentsSheet> {
  final _text = TextEditingController();
  List<TtReportComment>? _comments;
  TtReportComment? _editing;
  String? _loadError;
  String? _saveError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final comments = await widget.reports.listComments(widget.item.id);
      if (mounted) setState(() => _comments = comments);
    } catch (e) {
      if (mounted) setState(() => _loadError = userErrorText(e));
    }
  }

  void _edit(TtReportComment? comment) => setState(() {
    _editing = comment;
    _saveError = null;
    _text.text = comment?.text ?? '';
  });

  Future<void> _save() async {
    final text = _text.text.trim();
    if (text.isEmpty || _saving) return;
    final editing = _editing;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final saved = editing == null
          ? await widget.reports.addComment(widget.item.id, text)
          : await widget.reports.editComment(widget.item.id, editing.id, text);
      if (!mounted) return;
      final current = _comments ?? const [];
      final next = editing == null
          ? [...current, saved]
          : [for (final c in current) c.id == saved.id ? saved : c];
      setState(() {
        _comments = next;
        _saving = false;
        _editing = null;
        _text.clear();
      });
      widget.onChanged(next);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = userErrorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.chat_bubble_outline_rounded,
      title: 'Комментарии',
      subtitle: widget.item.displayTitle,
      onClose: () => Navigator.of(context).pop(),
    ),
    scrollable: false,
    body: _body(),
    footer: _comments == null
        ? null
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_saveError != null) AppErrorBanner(_saveError!),
              if (_editing != null)
                Row(
                  children: [
                    const Expanded(child: AppHint('Правка комментария')),
                    TextButton(
                      onPressed: () => _edit(null),
                      child: const Text('Отмена'),
                    ),
                  ],
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: appInputDecoration(
                        context,
                        'Новый комментарий…',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppToolButton(
                    icon: _editing == null
                        ? Icons.arrow_upward_rounded
                        : Icons.check_rounded,
                    tooltip: _editing == null ? 'Отправить' : 'Сохранить',
                    filled: true,
                    busy: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ],
          ),
  );

  Widget _body() {
    final comments = _comments;
    if (_loadError != null) {
      return TtReportFailure(text: _loadError!, onRetry: _load);
    }
    if (comments == null) return const TtLoadingBlock();
    if (comments.isEmpty) {
      return const Center(
        child: SingleChildScrollView(
          child: AppEmptyState(
            icon: Icons.forum_outlined,
            title: 'Комментариев пока нет',
          ),
        ),
      );
    }
    return ListView.separated(
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 10),
      itemCount: comments.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (_, i) => _comment(comments[comments.length - 1 - i]),
    );
  }

  Widget _comment(TtReportComment comment) {
    final mine = comment.authorId == widget.viewerId;
    final edited =
        comment.updatedAt.isNotEmpty && comment.updatedAt != comment.createdAt;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        widget.people.avatar(comment.authorId, size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mine ? 'Вы' : widget.people.name(comment.authorId),
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                ),
              ),
              AppHint(
                '${ttMomentLabel(comment.createdAt)}'
                '${edited ? ' · изменено' : ''}',
              ),
              const SizedBox(height: 4),
              SelectableText(
                comment.text,
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
            ],
          ),
        ),
        if (mine)
          IconButton(
            onPressed: () => _edit(comment),
            tooltip: 'Изменить',
            icon: const AppIcon(Icons.edit_outlined, size: 18),
          ),
      ],
    );
  }
}
