import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/files/file_device.dart';
import '../../../../core/files/file_preview_page.dart';
import '../../../../core/files/file_view.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/ticket_partner.dart';
import '../../domain/entities/ticket_write.dart';
import '../../domain/use_cases/ticket_workflows.dart';
import '../bloc/ticket_detail_bloc.dart';
import '../ticket_attachment_picker.dart';
import '../ticket_ui.dart';
import 'ticket_detail_approval.dart';
import 'ticket_detail_attachments.dart';
import 'ticket_detail_comments.dart';
import 'ticket_detail_components.dart';
import 'ticket_detail_overview.dart';

class TicketDetailActions {
  const TicketDetailActions({
    required this.partners,
    required this.submit,
    required this.approve,
    required this.reject,
    required this.attachment,
  });

  final Future<List<TicketPartner>> Function() partners;
  final Future<void> Function(int partnerId) submit;
  final Future<void> Function() approve;
  final Future<void> Function(String comment) reject;
  final Future<Uint8List> Function(String path) attachment;
}

class TicketDetailContent extends StatefulWidget {
  const TicketDetailContent({
    super.key,
    required this.ready,
    required this.pickAttachment,
    required this.onSave,
    required this.onStatusChanged,
    required this.onComment,
    required this.onRefresh,
    required this.actions,
    this.device = const PlatformFileDevice(),
  });

  final TicketDetailReady ready;
  final TicketAttachmentPicker pickAttachment;
  final Future<void> Function(UpdateTicketInput) onSave;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onComment;
  final RefreshCallback onRefresh;
  final TicketDetailActions actions;
  final FileDevice device;

  @override
  State<TicketDetailContent> createState() => _TicketDetailContentState();
}

class _TicketDetailContentState extends State<TicketDetailContent> {
  final _theme = TextEditingController();
  final _description = TextEditingController();
  final _comment = TextEditingController();
  bool _editing = false;
  bool _picking = false;
  bool _submitting = false;
  String _category = '';
  String _priority = '';
  TicketAttachment? _attachment;
  bool _removeAttachment = false;
  bool _opening = false;
  bool _choosing = false;

  @override
  void dispose() {
    _theme.dispose();
    _description.dispose();
    _comment.dispose();
    super.dispose();
  }

  void _startEdit() {
    final ticket = widget.ready.ticket;
    _theme.text = ticket.theme;
    _description.text = ticket.description;
    setState(() {
      _editing = true;
      _category = ticket.category;
      _priority = ticket.priority;
      _attachment = null;
      _removeAttachment = false;
    });
  }

  void _cancelEdit() => setState(() {
    _editing = false;
    _attachment = null;
    _removeAttachment = false;
  });

  void _showMessage(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  String _errorText(Object error) =>
      error is TicketValidationException ? '$error' : userErrorText(error);

  Future<void> _withAttachment(
    Future<void> Function(FileContent content) use,
  ) async {
    final path = widget.ready.ticket.attachmentPath;
    if (path == null || _opening) return;
    setState(() => _opening = true);
    try {
      final bytes = await widget.actions.attachment(path);
      if (mounted) {
        await use((name: attachmentDisplayName(path), bytes: bytes));
      }
    } catch (e) {
      if (mounted) _showMessage(_errorText(e));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _openAttachment() => _withAttachment((content) async {
    setState(() => _opening = false);
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            FilePreviewPage(content: content, device: widget.device),
      ),
    );
  });

  void _saveAttachment() => _withAttachment((content) async {
    final saved = await widget.device.save(content);
    if (mounted && saved) _showMessage('Файл сохранён');
  });

  void _changeStatus(String status) {
    if (ticketStatusKind(status) == TicketStatusKind.approval) {
      _submitForApproval();
    } else {
      widget.onStatusChanged(status);
    }
  }

  Future<void> _submitForApproval() async {
    if (_choosing) return;
    setState(() => _choosing = true);
    try {
      final partners = await widget.actions.partners();
      if (!mounted) return;
      final partner = await showAppSearchSheet<TicketPartner>(
        context: context,
        title: 'Отправить на согласование',
        subtitle: 'Выбранному партнёру придёт уведомление',
        icon: Icons.how_to_reg_outlined,
        searchHint: 'Найти партнёра',
        emptyText: 'Партнёры не найдены',
        search: (query) => [
          for (final partner in partners)
            if (partner.matches(query)) partner,
        ],
        itemBuilder: (context, partner, onTap) => ListTile(
          title: Text(partner.name),
          subtitle: partner.email.isEmpty || partner.email == partner.name
              ? null
              : Text(partner.email),
          onTap: onTap,
        ),
      );
      if (partner == null || !mounted) return;
      await widget.actions.submit(partner.id);
      if (mounted) _showMessage('Заявка отправлена на согласование');
    } catch (e) {
      if (mounted) _showMessage(_errorText(e));
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  }

  Future<void> _approve() async {
    try {
      await widget.actions.approve();
      if (mounted) _showMessage('Заявка согласована');
    } catch (e) {
      if (mounted) _showMessage(_errorText(e));
    }
  }

  Future<void> _reject() async {
    var comment = '';
    while (mounted) {
      final text = await showAppTextPromptSheet(
        context: context,
        title: 'Отклонить заявку?',
        message: 'Автор увидит причину отказа',
        hint: 'Причина отказа',
        confirmLabel: 'Отклонить',
        icon: Icons.block_rounded,
        danger: true,
        required: true,
        initialValue: comment,
      );
      if (text == null || !mounted) return;
      comment = text;
      try {
        await widget.actions.reject(text);
        if (mounted) _showMessage('Заявка отклонена');
        return;
      } catch (e) {
        if (mounted) _showMessage(_errorText(e));
      }
    }
  }

  Future<void> _pickAttachment() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final file = await widget.pickAttachment();
      if (!mounted || !_editing || file == null) return;
      setState(() {
        _attachment = file;
        _removeAttachment = false;
      });
    } catch (e) {
      if (mounted) _showMessage('$e');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (_submitting || _picking) return;
    setState(() => _submitting = true);
    try {
      await widget.onSave(
        UpdateTicketInput(
          theme: _theme.text,
          description: _description.text,
          category: _category,
          priority: _priority,
          clearAttachment: _removeAttachment,
          attachmentPath: _attachment?.path,
          attachmentFileName: _attachment?.name,
        ),
      );
      if (!mounted) return;
      _cancelEdit();
      _showMessage('Изменения сохранены');
    } catch (e) {
      if (mounted) _showMessage('$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = widget.ready;
    final editing = ready.canManage && _editing;
    final saving = ready.saving || _submitting;
    final existing = ready.ticket.attachmentPath;
    final hasAttachment =
        existing != null && existing.trim().isNotEmpty && !_removeAttachment;
    return RefreshIndicator.adaptive(
      onRefresh: () async {
        if (!_editing) await widget.onRefresh();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          TicketDetailEntrance(
            child: TicketDetailHeading(
              ticket: ready.ticket,
              controller: _theme,
              editing: editing,
              saving: saving,
              onEdit: ready.canManage && !ready.updatingStatus
                  ? _startEdit
                  : null,
              onCancel: saving || _picking ? null : _cancelEdit,
              onSave: saving || _picking ? null : _save,
            ),
          ),
          const SizedBox(height: 16),
          TicketDetailEntrance(
            delayMs: 80,
            child: TicketDetailDescription(
              description: ready.ticket.description,
              controller: editing ? _description : null,
              saving: saving,
            ),
          ),
          const SizedBox(height: 12),
          TicketDetailEntrance(
            delayMs: 140,
            child: TicketDetailMetadata(
              ready: ready,
              editing: editing,
              saving: saving,
              priority: _priority,
              category: _category,
              onPriority: (value) => setState(() => _priority = value),
              onCategory: (value) => setState(() => _category = value),
              onStatus: _changeStatus,
              choosing: _choosing,
            ),
          ),
          if (TicketDetailApproval.visibleFor(ready)) ...[
            const SizedBox(height: 12),
            TicketDetailApproval(
              ready: ready,
              onApprove: _approve,
              onReject: _reject,
            ),
          ],
          if (hasAttachment || editing) ...[
            const SizedBox(height: 12),
            TicketDetailEntrance(
              delayMs: 170,
              child: TicketDetailAttachments(
                existingPath: hasAttachment ? existing : null,
                selectedName: _attachment?.name,
                removed: _removeAttachment,
                editing: editing,
                disabled: saving || _picking,
                loading: _opening,
                onOpen: _openAttachment,
                onSave: _saveAttachment,
                onPick: _pickAttachment,
                onRemove: () => setState(() => _removeAttachment = true),
                onClearSelection: () => setState(() => _attachment = null),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TicketDetailEntrance(
            delayMs: 200,
            child: TicketDetailComments(
              ready: ready,
              controller: _comment,
              onSubmit: widget.onComment,
            ),
          ),
        ],
      ),
    );
  }
}
