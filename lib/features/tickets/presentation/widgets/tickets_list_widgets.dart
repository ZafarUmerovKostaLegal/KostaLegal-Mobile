import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';

import '../../domain/entities/ticket.dart';
import '../bloc/tickets_list_bloc.dart';
import '../ticket_ui.dart';

Color _soft(BuildContext context, Color color) => color.withValues(
  alpha: Theme.of(context).brightness == Brightness.dark ? 0.22 : 0.10,
);

class TicketKpiStrip extends StatelessWidget {
  const TicketKpiStrip({
    super.key,
    required this.ready,
    required this.onSelect,
  });

  final TicketsListReady ready;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final stats = ready.stats;
    final active = ready.statusFilter;
    final inProgress = ready.resolveStatusValue(TicketStatsBucket.inProgress);
    final closed = ready.resolveStatusValue(TicketStatsBucket.closed);
    final impossible = ready.resolveStatusValue(TicketStatsBucket.impossible);
    final scheme = Theme.of(context).colorScheme;
    final items = [
      (
        'Всего',
        stats.total,
        Icons.inbox_outlined,
        scheme.primary,
        null as String?,
      ),
      (
        'В работе',
        stats.inProgress,
        Icons.timelapse_rounded,
        ticketStatusColor('in_progress'),
        inProgress,
      ),
      (
        'Закрыто',
        stats.closed,
        Icons.task_alt_rounded,
        ticketStatusColor('closed'),
        closed,
      ),
      (
        'Невозможно',
        stats.impossible,
        Icons.block_rounded,
        ticketStatusColor('impossible'),
        impossible,
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth >= 560 ? 4 : 2;
        final width = (c.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, count, icon, color, value) in items)
              SizedBox(
                width: width,
                child: _Kpi(
                  label: label,
                  count: count,
                  icon: icon,
                  color: color,
                  selected: active == value,
                  onTap: () => onSelect(active == value ? null : value),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.label,
    required this.count,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? _soft(context, color) : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected
              ? color
              : scheme.outlineVariant.withValues(alpha: 0.6),
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _soft(context, color),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: AppIcon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TicketSearchRow extends StatelessWidget {
  const TicketSearchRow({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onFilters,
    required this.activeFilters,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onFilters;
  final int activeFilters;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) => TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Поиск по теме или описанию',
                prefixIcon: const AppIcon(Icons.search_rounded),
                suffixIcon: value.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Очистить',
                        icon: const AppIcon(Icons.close_rounded),
                        onPressed: () {
                          controller.clear();
                          onChanged('');
                        },
                      ),
                isDense: true,
                filled: true,
                fillColor: scheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Badge(
          isLabelVisible: activeFilters > 0,
          label: Text('$activeFilters'),
          child: IconButton.filledTonal(
            tooltip: 'Фильтры',
            onPressed: onFilters,
            icon: const AppIcon(Icons.tune_rounded),
          ),
        ),
      ],
    );
  }
}

Future<({String? status, String? priority})?> showTicketFiltersSheet({
  required BuildContext context,
  required TicketsListReady ready,
}) {
  return showAppSheet(
    context: context,
    builder: (_) => _FiltersSheet(ready: ready),
  );
}

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({required this.ready});

  final TicketsListReady ready;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late String? _status = widget.ready.statusFilter;
  late String? _priority = widget.ready.priorityFilter;

  @override
  Widget build(BuildContext context) {
    final ready = widget.ready;
    final counts = <String, int>{};
    for (final t in ready.tickets) {
      counts[t.status] = (counts[t.status] ?? 0) + 1;
    }
    final active = (_status == null ? 0 : 1) + (_priority == null ? 0 : 1);
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.tune_rounded,
        caption: 'IT-заявки',
        title: 'Фильтры',
        subtitle: active == 0 ? 'Без фильтров' : 'Активно: $active',
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionLabel('Статус'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Все статусы'),
                selected: _status == null,
                onSelected: (_) => setState(() => _status = null),
              ),
              for (final s in ready.statuses)
                ChoiceChip(
                  avatar: CircleAvatar(
                    radius: 5,
                    backgroundColor: ticketStatusColor(s.value),
                  ),
                  label: Text('${s.label} · ${counts[s.value] ?? 0}'),
                  selected: _status == s.value,
                  onSelected: (_) => setState(() => _status = s.value),
                ),
            ],
          ),
          const SizedBox(height: 20),
          const _SectionLabel('Приоритет'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Любой'),
                selected: _priority == null,
                onSelected: (_) => setState(() => _priority = null),
              ),
              for (final p in ready.priorities)
                ChoiceChip(
                  avatar: AppIcon(
                    Icons.flag_rounded,
                    size: 16,
                    color: ticketPriorityColor(p.value),
                  ),
                  label: Text(p.label),
                  selected: _priority == p.value,
                  onSelected: (_) => setState(() => _priority = p.value),
                ),
            ],
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        secondaryLabel: 'Сбросить',
        onSecondary: () =>
            Navigator.of(context).pop((status: null, priority: null)),
        primaryLabel: 'Показать',
        onPrimary: () =>
            Navigator.of(context).pop((status: _status, priority: _priority)),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class TicketActiveFilters extends StatelessWidget {
  const TicketActiveFilters({
    super.key,
    required this.ready,
    required this.onClearStatus,
    required this.onClearPriority,
    required this.onClearAll,
  });

  final TicketsListReady ready;
  final VoidCallback onClearStatus;
  final VoidCallback onClearPriority;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final status = ready.statusFilter;
    final priority = ready.priorityFilter;
    if (status == null && priority == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (status != null)
            InputChip(
              avatar: CircleAvatar(
                radius: 5,
                backgroundColor: ticketStatusColor(status),
              ),
              label: Text(ready.statusLabel(status)),
              onDeleted: onClearStatus,
            ),
          if (priority != null)
            InputChip(
              avatar: AppIcon(
                Icons.flag_rounded,
                size: 16,
                color: ticketPriorityColor(priority),
              ),
              label: Text(ready.priorityLabel(priority)),
              onDeleted: onClearPriority,
            ),
          if (status != null && priority != null)
            TextButton(
              onPressed: onClearAll,
              child: const Text('Сбросить все'),
            ),
        ],
      ),
    );
  }
}

class TicketCard extends StatelessWidget {
  const TicketCard({
    super.key,
    required this.ticket,
    required this.ready,
    required this.showAuthor,
    required this.onTap,
  });

  final Ticket ticket;
  final TicketsListReady ready;
  final bool showAuthor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statusColor = ticketStatusColor(ticket.status);
    final priorityColor = ticketPriorityColor(ticket.priority);
    final muted = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    final closed = ticketStatusKind(ticket.status) == TicketStatusKind.closed;

    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Tooltip(
                message: 'Приоритет: ${ready.priorityLabel(ticket.priority)}',
                child: SizedBox(
                  width: 4,
                  child: ColoredBox(color: priorityColor),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              ticket.theme,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                                color: closed ? scheme.onSurfaceVariant : null,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _StatusPill(
                            label: ready.statusLabel(ticket.status),
                            color: statusColor,
                          ),
                        ],
                      ),
                      if (ticket.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          ticket.description.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: muted.copyWith(fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('#${ticket.id}', style: muted),
                          _Meta(
                            icon: Icons.flag_rounded,
                            text: ready.priorityLabel(ticket.priority),
                            color: priorityColor,
                          ),
                          if (ticket.category.trim().isNotEmpty)
                            _Meta(
                              icon: Icons.sell_outlined,
                              text: ticket.category,
                            ),
                          if (showAuthor)
                            _Meta(
                              icon: Icons.person_outline_rounded,
                              text: ready.authorName(ticket.createdByUserId),
                            ),
                          if (ticket.attachmentPath?.isNotEmpty ?? false)
                            const _Meta(
                              icon: Icons.attach_file_rounded,
                              text: '',
                            ),
                          _Meta(
                            icon: Icons.schedule_rounded,
                            text: formatTicketDateShort(ticket.createdAt),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _soft(context, color),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(icon, size: 14, color: color ?? muted),
        if (text.isNotEmpty) ...[
          const SizedBox(width: 3),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
        ],
      ],
    );
  }
}
