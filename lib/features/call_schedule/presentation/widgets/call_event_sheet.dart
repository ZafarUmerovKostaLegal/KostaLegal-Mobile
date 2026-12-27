import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/call_logic.dart';
import '../../domain/call_models.dart';
import '../call_device.dart';

String callDateLong(DateTime day) {
  final text = DateFormat('EEEE, d MMMM y', 'ru').format(day);
  return text[0].toUpperCase() + text.substring(1);
}

class CallEventSheet extends StatelessWidget {
  const CallEventSheet({super.key, required this.event, required this.device});

  final CallEvent event;
  final CallDevice device;

  Future<void> _open(BuildContext context, Uri uri) async {
    if (!await device.open(uri) && context.mounted) {
      context.showAppMessage('Не удалось открыть ссылку');
    }
  }

  @override
  Widget build(BuildContext context) {
    final duration = event.allDay ? '' : callDuration(event.minutes);
    return AppSheetLayout(
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      header: AppSheetHeader(
        icon: Icons.phone_in_talk_outlined,
        title: event.title,
        subtitle: callDateLong(event.start),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Line(
            icon: Icons.schedule_rounded,
            text: [
              callTime(event),
              if (duration.isNotEmpty) duration,
            ].join(' · '),
          ),
          if (event.place.isNotEmpty)
            _Line(icon: Icons.place_outlined, text: event.place),
          if (event.participants.isNotEmpty)
            _Line(
              icon: Icons.people_outline_rounded,
              text: event.participants.join('\n'),
            ),
          if (event.description.isNotEmpty)
            _Line(icon: Icons.notes_rounded, text: event.description),
          for (final link in event.links)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: switch (safeCallUri(link.url)) {
                final uri? => FilledButton.tonalIcon(
                  onPressed: () => _open(context, uri),
                  style: appButtonStyle,
                  icon: const AppIcon(Icons.link_rounded, size: 18),
                  label: Text(callLinkLabel(link)),
                ),
                null => const AppHint('Ссылка на встречу небезопасна'),
              },
            ),
        ],
      ),
      footer: const AppSheetCancelButton(label: 'Закрыть'),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: AppIcon(icon, size: 18, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SelectableText(
              text,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
