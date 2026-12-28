import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/entities/ticket.dart';
import '../bloc/ticket_detail_bloc.dart';
import '../ticket_ui.dart';
import 'ticket_detail_components.dart';
import 'ticket_filter_dropdown.dart';

class TicketDetailHeading extends StatelessWidget {
  const TicketDetailHeading({
    super.key,
    required this.ticket,
    required this.controller,
    required this.editing,
    required this.saving,
    required this.onEdit,
    required this.onCancel,
    required this.onSave,
  });

  final Ticket ticket;
  final TextEditingController controller;
  final bool editing;
  final bool saving;
  final VoidCallback? onEdit;
  final VoidCallback? onCancel;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (editing)
          TextField(
            controller: controller,
            enabled: !saving,
            decoration: const InputDecoration(
              labelText: 'Тема',
              border: OutlineInputBorder(),
            ),
          )
        else
          Text(
            ticket.theme,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.2,
              letterSpacing: -0.3,
            ),
          ),
        const SizedBox(height: 12),
        if (!editing)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TicketDetailChip(
                icon: Icons.flag_outlined,
                label: ticket.priority,
                color: ticketPriorityChipColor(ticket.priority),
              ),
              TicketDetailChip(
                icon: Icons.category_outlined,
                label: ticket.category,
                color: muted,
              ),
              TicketDetailChip(
                icon: Icons.calendar_today_outlined,
                label: formatTicketDateShort(ticket.createdAt),
                color: muted,
              ),
            ],
          ),
        if (editing) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              TextButton(onPressed: onCancel, child: const Text('Отмена')),
              const Spacer(),
              FilledButton.icon(
                onPressed: onSave,
                icon: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: AppSpinner(strokeWidth: 2, color: Colors.white),
                      )
                    : const AppIcon(Icons.check_rounded, size: 18),
                label: const Text('Сохранить'),
              ),
            ],
          ),
        ] else if (onEdit != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onEdit,
            icon: const AppIcon(Icons.edit_outlined, size: 18),
            label: const Text('Редактировать'),
          ),
        ],
      ],
    );
  }
}

class TicketDetailDescription extends StatelessWidget {
  const TicketDetailDescription({
    super.key,
    required this.description,
    required this.controller,
    required this.saving,
  });

  final String description;
  final TextEditingController? controller;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final empty = description.trim().isEmpty;
    return TicketDetailPanel(
      title: 'Описание',
      icon: Icons.notes_rounded,
      child: controller != null
          ? TextField(
              controller: controller,
              enabled: !saving,
              minLines: 4,
              maxLines: 10,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Описание…',
                alignLabelWithHint: true,
              ),
            )
          : Text(
              empty ? 'Без описания' : description,
              style: TextStyle(
                fontSize: 15,
                height: 1.45,
                color: empty ? scheme.onSurfaceVariant : scheme.onSurface,
                fontStyle: empty ? FontStyle.italic : FontStyle.normal,
              ),
            ),
    );
  }
}

class TicketDetailMetadata extends StatelessWidget {
  const TicketDetailMetadata({
    super.key,
    required this.ready,
    required this.editing,
    required this.saving,
    required this.priority,
    required this.category,
    required this.onPriority,
    required this.onCategory,
    required this.onStatus,
    this.choosing = false,
  });

  final TicketDetailReady ready;
  final bool editing;
  final bool saving;
  final String priority;
  final String category;
  final ValueChanged<String> onPriority;
  final ValueChanged<String> onCategory;
  final ValueChanged<String> onStatus;
  final bool choosing;

  @override
  Widget build(BuildContext context) {
    final ticket = ready.ticket;
    final busy = ready.updatingStatus || ready.deciding || choosing;
    return TicketDetailPanel(
      title: 'Сведения',
      icon: Icons.info_outline_rounded,
      child: Column(
        children: [
          TicketDetailInfoRow(
            label: 'Статус',
            valueWidget: Row(
              children: [
                TicketDetailStatusDot(color: ticketStatusColor(ticket.status)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    ticket.status,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (editing) ...[
            const SizedBox(height: 4),
            TicketSelectionField(
              label: 'Приоритет',
              value: priority,
              options: _lookupOptions(ready.priorities),
              onChanged: saving ? null : onPriority,
            ),
            const SizedBox(height: 10),
            TicketSelectionField(
              label: 'Категория',
              value: category,
              options: [
                for (final item in ticketCategories)
                  TicketFilterOption(value: item, label: item),
              ],
              onChanged: saving ? null : onCategory,
            ),
          ] else ...[
            TicketDetailInfoRow(label: 'Приоритет', value: ticket.priority),
            TicketDetailInfoRow(label: 'Категория', value: ticket.category),
          ],
          TicketDetailInfoRow(
            label: 'Автор',
            value: ready.labelFor(ticket.createdByUserId),
          ),
          TicketDetailInfoRow(
            label: 'Создан',
            value: formatTicketDate(ticket.createdAt),
          ),
          if (ready.canManage && !editing) ...[
            const SizedBox(height: 10),
            TicketSelectionField(
              label: 'Изменить статус',
              placeholder: 'Статус',
              value: ready.statuses.any((item) => item.value == ticket.status)
                  ? ticket.status
                  : null,
              options: _lookupOptions(ready.statuses),
              onChanged: busy ? null : onStatus,
            ),
            if (busy) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(minHeight: 2),
            ],
          ],
        ],
      ),
    );
  }
}

List<TicketFilterOption> _lookupOptions(List<TicketLookupItem> items) => [
  for (final item in items)
    TicketFilterOption(value: item.value, label: item.label),
];
