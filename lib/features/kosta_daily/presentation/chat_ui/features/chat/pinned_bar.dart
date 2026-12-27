import 'package:flutter/material.dart';

import '../../../../../../core/widgets/app_icon.dart';
import '../../../../domain/entities/chat_entities.dart';
import '../../core/motion.dart';

class PinnedBar extends StatelessWidget {
  const PinnedBar({
    super.key,
    required this.pins,
    required this.labelFor,
    required this.onUnpin,
  });

  final ChatPins pins;
  final String Function(int userId) labelFor;
  final ValueChanged<int> onUnpin;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pin = pins.items.isEmpty ? null : pins.items.first;

    return AnimatedSize(
      duration: Motion.medium,
      curve: Motion.enter,
      alignment: Alignment.topCenter,
      child: pin == null
          ? const SizedBox(width: double.infinity)
          : Material(
              color: scheme.surface,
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
                            pins.items.length > 1
                                ? 'Закреплённое сообщение · ${pins.items.length}'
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
    );
  }
}
