import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../bloc/ticket_detail_bloc.dart';
import '../ticket_ui.dart';
import 'ticket_detail_components.dart';

class TicketDetailApproval extends StatelessWidget {
  const TicketDetailApproval({
    super.key,
    required this.ready,
    required this.onApprove,
    required this.onReject,
  });

  final TicketDetailReady ready;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  static bool visibleFor(TicketDetailReady ready) =>
      isTicketOnApproval(ready.ticket) ||
      visibleRejection(ready.ticket).isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ticket = ready.ticket;
    final rejection = visibleRejection(ticket);
    if (rejection.isNotEmpty) {
      return TicketDetailPanel(
        title: 'Причина отказа',
        icon: Icons.block_rounded,
        child: SelectableText(
          rejection,
          style: const TextStyle(fontSize: 15, height: 1.45),
        ),
      );
    }
    final partner = switch (ticket.partnerUserId) {
      final id? => ready.displayNames[id],
      null => null,
    };
    return TicketDetailPanel(
      title: 'Согласование',
      icon: Icons.how_to_reg_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            ready.canDecide
                ? 'Заявка ожидает вашего решения'
                : partner == null
                ? 'Заявка ожидает решения назначенного партнёра'
                : 'Заявка ожидает решения партнёра: $partner',
            style: const TextStyle(fontSize: 15, height: 1.4),
          ),
          if (ready.canDecide) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: ready.deciding ? null : onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.error,
                    ),
                    child: const Text('Отклонить'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: ready.deciding ? null : onApprove,
                    icon: ready.deciding
                        ? const SizedBox.square(
                            dimension: 16,
                            child: AppSpinner(strokeWidth: 2),
                          )
                        : const AppIcon(Icons.check_rounded, size: 18),
                    label: const Text('Согласовать'),
                  ),
                ),
              ],
            ),
          ] else if (ready.deciding) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(minHeight: 2),
          ],
        ],
      ),
    );
  }
}
