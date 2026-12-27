import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/corr_logic.dart';
import '../../domain/corr_models.dart';
import '../corr_ui.dart';

class CorrTile extends StatelessWidget {
  const CorrTile({super.key, required this.document, required this.onTap});

  final CorrDocument document;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      color: scheme.onSurfaceVariant,
    );
    final partner = document.partner;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        corrNumber(document),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      corrDate(document.registeredAt ?? document.createdAt),
                      style: muted,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  document.subject.isEmpty ? 'Без темы' : document.subject,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  document.counterparty.isEmpty ? '—' : document.counterparty,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
                if (partner != null)
                  Text(
                    'Партнёр: ${partner.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    CorrStatusTag(document.status),
                    AppTag(
                      label: document.type.label,
                      color: const Color(0xFF64748B),
                    ),
                    if (document.commentsCount > 0)
                      AppTag(
                        label: '${document.commentsCount}',
                        color: const Color(0xFF64748B),
                        icon: Icons.chat_bubble_outline_rounded,
                      ),
                    if (document.incoming && !document.hasScan)
                      const AppTag(
                        label: 'Нет скана',
                        color: Color(0xFFDC2626),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CorrFileRow extends StatelessWidget {
  const CorrFileRow({
    super.key,
    required this.file,
    required this.busy,
    required this.onOpen,
    required this.onSave,
  });

  final CorrFile file;
  final bool busy;
  final VoidCallback? onOpen;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            AppIcon(
              Icons.insert_drive_file_outlined,
              size: 22,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  AppHint(
                    [
                      if (file.kind == CorrFileKind.signed) 'Подписанный скан',
                      if (file.kind == CorrFileKind.scan) 'Скан',
                      corrSize(file.size),
                    ].join(' · '),
                  ),
                ],
              ),
            ),
            SizedBox.square(
              dimension: 44,
              child: busy
                  ? const Center(
                      child: SizedBox.square(
                        dimension: 18,
                        child: AppSpinner(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      tooltip: 'Скачать',
                      onPressed: onSave,
                      icon: const AppIcon(Icons.download_rounded, size: 21),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
