import 'package:flutter/material.dart';

import '../../domain/entities/ticket_write.dart';
import '../bloc/ticket_detail_bloc.dart';
import '../ticket_attachment_picker.dart';
import 'ticket_detail_attachments.dart';
import 'ticket_detail_comments.dart';
import 'ticket_detail_components.dart';
import 'ticket_detail_overview.dart';

class TicketDetailContent extends StatefulWidget {
  const TicketDetailContent({
    super.key,
    required this.ready,
    required this.pickAttachment,
    required this.onSave,
    required this.onStatusChanged,
    required this.onComment,
    required this.onRefresh,
  });

  final TicketDetailReady ready;
  final TicketAttachmentPicker pickAttachment;
  final Future<void> Function(UpdateTicketInput) onSave;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onComment;
  final RefreshCallback onRefresh;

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
              onStatus: widget.onStatusChanged,
            ),
          ),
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
