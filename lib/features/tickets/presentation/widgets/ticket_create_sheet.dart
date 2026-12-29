import 'package:flutter/material.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';

import '../../domain/entities/ticket.dart';
import '../ticket_attachment_picker.dart';
import '../ticket_ui.dart';
import 'ticket_create_attachment_field.dart';
import 'ticket_filter_dropdown.dart';

Future<bool?> showTicketCreateSheet({
  required BuildContext context,
  required List<TicketLookupItem> priorities,
  TicketAttachmentPicker pickAttachment = pickTicketAttachment,
  required Future<void> Function({
    required String theme,
    required String description,
    required String category,
    required String priority,
    String? attachmentPath,
    String? attachmentFileName,
  })
  onSubmit,
}) {
  return showAppSheet<bool>(
    context: context,
    builder: (ctx) => TicketCreateSheet(
      priorities: priorities,
      onSubmit: onSubmit,
      pickAttachment: pickAttachment,
    ),
  );
}

class TicketCreateSheet extends StatefulWidget {
  const TicketCreateSheet({
    super.key,
    required this.priorities,
    required this.onSubmit,
    this.pickAttachment = pickTicketAttachment,
  });

  final List<TicketLookupItem> priorities;
  final TicketAttachmentPicker pickAttachment;
  final Future<void> Function({
    required String theme,
    required String description,
    required String category,
    required String priority,
    String? attachmentPath,
    String? attachmentFileName,
  })
  onSubmit;

  @override
  State<TicketCreateSheet> createState() => _TicketCreateSheetState();
}

class _TicketCreateSheetState extends State<TicketCreateSheet> {
  final _theme = TextEditingController();
  final _description = TextEditingController();
  late String _category;
  late String _priority;
  TicketAttachment? _attachment;
  bool _picking = false;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _category = ticketCategories.first;
    _priority = resolveDefaultTicketPriority(widget.priorities);
  }

  @override
  void dispose() {
    _theme.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final file = await widget.pickAttachment();
      if (!mounted || file == null) return;
      setState(() {
        _attachment = file;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = userErrorText(e));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _submit() async {
    if (_submitting || _picking) return;
    final theme = _theme.text.trim();
    final description = _description.text.trim();
    if (theme.isEmpty || description.isEmpty) {
      setState(() => _error = 'Заполните тему и описание');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onSubmit(
        theme: theme,
        description: description,
        category: _category,
        priority: _priority,
        attachmentPath: _attachment?.path,
        attachmentFileName: _attachment?.name,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = userErrorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.note_add_outlined,
        caption: 'IT-заявки',
        title: 'Новый тикет',
        subtitle: 'Опишите проблему — мы возьмём её в работу',
        onClose: _submitting ? null : () => Navigator.of(context).pop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppLabeledField(
            label: 'Тема',
            required: true,
            child: AppTextField(
              controller: _theme,
              enabled: !_submitting,
              hint: 'Кратко опишите проблему',
            ),
          ),
          AppLabeledField(
            label: 'Описание',
            required: true,
            child: AppTextField(
              controller: _description,
              enabled: !_submitting,
              hint: 'Подробности, шаги воспроизведения…',
              lines: 3,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TicketSelectionField(
                  label: 'Категория',
                  value: _category,
                  options: [
                    for (final item in ticketCategories)
                      TicketFilterOption(value: item, label: item),
                  ],
                  onChanged: _submitting
                      ? null
                      : (value) => setState(() => _category = value),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TicketSelectionField(
                  label: 'Приоритет',
                  value: _priority,
                  options: [
                    for (final item in widget.priorities)
                      TicketFilterOption(value: item.value, label: item.label),
                  ],
                  onChanged: _submitting
                      ? null
                      : (value) => setState(() => _priority = value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TicketCreateAttachmentField(
            fileName: _attachment?.name,
            onPick: _submitting || _picking ? null : _pickFile,
            onClear: _submitting || _picking
                ? null
                : () => setState(() => _attachment = null),
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 10),
            AppErrorBanner(error),
          ],
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Создать тикет',
        onPrimary: _picking ? null : _submit,
        busy: _submitting,
      ),
    );
  }
}
