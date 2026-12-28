import 'package:flutter/material.dart';

import '../../../../../../core/widgets/app_icon.dart';
import '../../../../domain/entities/chat_entities.dart';
import '../../core/motion.dart';

class PinnedBar extends StatefulWidget {
  const PinnedBar({
    super.key,
    required this.pins,
    required this.labelFor,
    required this.onUnpin,
    required this.onOpen,
  });

  final ChatPins pins;
  final String Function(int userId) labelFor;
  final ValueChanged<int> onUnpin;
  final ValueChanged<int> onOpen;

  @override
  State<PinnedBar> createState() => _PinnedBarState();
}

class _PinnedBarState extends State<PinnedBar> {
  int _index = 0;

  void _open(ChatPinnedMessage pin) {
    widget.onOpen(pin.messageId);
    setState(() => _index = (_index + 1) % widget.pins.items.length);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final PinnedBar(:pins, :labelFor, :onUnpin) = widget;
    final count = pins.items.length;
    final index = _index < count ? _index : 0;
    final pin = count == 0 ? null : pins.items[index];

    return AnimatedSize(
      duration: Motion.medium,
      curve: Motion.enter,
      alignment: Alignment.topCenter,
      child: pin == null
          ? const SizedBox(width: double.infinity)
          : Material(
              color: scheme.surface,
              child: InkWell(
                onTap: () => _open(pin),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: scheme.outlineVariant),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(width: 2, height: 34, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              count > 1
                                  ? 'Закреплённое сообщение ${index + 1} из $count'
                                  : 'Закреплённое сообщение',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.primary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              pin.preview.trim().isEmpty
                                  ? labelFor(pin.authorUserId)
                                  : '${labelFor(pin.authorUserId)}: '
                                        '${pin.preview.replaceAll('\n', ' ')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (pins.canPin)
                        IconButton(
                          tooltip: 'Открепить',
                          icon: const AppIcon(Icons.close, size: 20),
                          color: scheme.onSurfaceVariant,
                          onPressed: () => onUnpin(pin.messageId),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: AppIcon(
                            Icons.push_pin_outlined,
                            size: 20,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
