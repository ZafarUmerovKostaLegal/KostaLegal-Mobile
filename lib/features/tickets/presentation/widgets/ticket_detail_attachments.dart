import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../ticket_ui.dart';
import 'ticket_detail_components.dart';

class TicketDetailAttachments extends StatelessWidget {
  const TicketDetailAttachments({
    super.key,
    required this.existingPath,
    required this.selectedName,
    required this.removed,
    required this.editing,
    required this.disabled,
    required this.onPick,
    required this.onRemove,
    required this.onClearSelection,
    required this.loading,
    required this.onOpen,
    required this.onSave,
  });

  final String? existingPath;
  final String? selectedName;
  final bool removed;
  final bool editing;
  final bool disabled;
  final VoidCallback onPick;
  final VoidCallback onRemove;
  final VoidCallback onClearSelection;
  final bool loading;
  final VoidCallback onOpen;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => TicketDetailPanel(
    title: 'Вложение',
    icon: Icons.attach_file_rounded,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (existingPath != null && selectedName == null)
          ListTile(
            onTap: loading ? null : onOpen,
            contentPadding: EdgeInsets.zero,
            leading: const AppIcon(Icons.insert_drive_file_outlined),
            title: Text(
              attachmentDisplayName(existingPath),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: const Text('Нажмите, чтобы открыть'),
            trailing: loading
                ? const SizedBox.square(
                    dimension: 20,
                    child: AppSpinner(strokeWidth: 2),
                  )
                : editing
                ? IconButton(
                    tooltip: 'Удалить',
                    onPressed: disabled ? null : onRemove,
                    icon: const AppIcon(Icons.delete_outline),
                  )
                : IconButton(
                    tooltip: 'Скачать',
                    onPressed: onSave,
                    icon: const AppIcon(Icons.download_rounded),
                  ),
          ),
        if (selectedName case final name?)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const AppIcon(Icons.upload_file_outlined),
            title: Text(name),
            subtitle: const Text('Новый файл'),
            trailing: IconButton(
              onPressed: disabled ? null : onClearSelection,
              icon: const AppIcon(Icons.close_rounded),
            ),
          ),
        if (editing && selectedName == null) ...[
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: disabled ? null : onPick,
            icon: const AppIcon(Icons.attach_file_rounded),
            label: Text(
              existingPath != null || removed
                  ? 'Заменить файл'
                  : 'Прикрепить файл',
            ),
          ),
        ],
      ],
    ),
  );
}
