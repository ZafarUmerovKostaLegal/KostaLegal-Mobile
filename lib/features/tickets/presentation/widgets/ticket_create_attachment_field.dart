import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';

class TicketCreateAttachmentField extends StatelessWidget {
  const TicketCreateAttachmentField({
    super.key,
    this.fileName,
    this.onPick,
    this.onClear,
  });

  final String? fileName;
  final VoidCallback? onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Вложение (до 15 МБ)',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onPick,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  AppIcon(
                    fileName == null
                        ? Icons.attach_file_rounded
                        : Icons.insert_drive_file_outlined,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      fileName ?? 'Выбрать файл',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: fileName == null
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                      ),
                    ),
                  ),
                  if (fileName != null)
                    IconButton(
                      onPressed: onClear,
                      icon: const AppIcon(Icons.close_rounded, size: 18),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
