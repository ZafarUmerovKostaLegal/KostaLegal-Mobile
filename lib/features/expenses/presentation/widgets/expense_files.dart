import 'package:flutter/material.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/files/file_view.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/expense_money.dart';

String expenseFileSize(int bytes) => bytes >= 1024 * 1024
    ? '${(bytes / 1024 / 1024).toStringAsFixed(1).replaceFirst('.', ',')} МБ'
    : '${(bytes / 1024).ceil()} КБ';

Future<List<LocalFile>> pickExpenseAttachments(
  BuildContext context,
  FileDevice device, {
  required String title,
}) async {
  final picked = await pickLocalFiles(
    context,
    device,
    title: title,
    several: true,
    problem: (file) => file.size > expenseAttachmentMaxBytes
        ? 'Файл «${file.name}» больше 15 МБ'
        : null,
  );
  if (picked.error case final error? when context.mounted) {
    context.showAppMessage(error);
  }
  return picked.files;
}

class ExpenseFileRow extends StatelessWidget {
  const ExpenseFileRow({
    super.key,
    required this.name,
    required this.size,
    this.note,
    this.onOpen,
    this.onRemove,
  });

  final String name;
  final int size;
  final String? note;
  final VoidCallback? onOpen;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            AppIcon(
              Icons.insert_drive_file_outlined,
              size: 20,
              color: scheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  AppHint([?note, expenseFileSize(size)].join(' · ')),
                ],
              ),
            ),
            if (onRemove != null)
              IconButton(
                onPressed: onRemove,
                tooltip: 'Удалить файл',
                icon: AppIcon(
                  Icons.close_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
