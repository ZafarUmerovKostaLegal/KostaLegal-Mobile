import 'package:flutter/material.dart';

import '../widgets/app_controls.dart';
import 'file_device.dart';
import 'file_view.dart';

const _unavailable = AppEmptyState(
  icon: Icons.insert_drive_file_outlined,
  title: 'Предпросмотр недоступен',
  text: 'Скачайте файл и откройте его в подходящем приложении',
);

class FilePreviewPage extends StatelessWidget {
  const FilePreviewPage({
    super.key,
    required this.content,
    required this.device,
  });

  final FileContent content;
  final FileDevice device;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(content.name)),
    body: switch (fileViewOf(content.bytes)) {
      FileView.pdf => device.pdf(content),
      FileView.image => InteractiveViewer(
        maxScale: 5,
        child: Center(
          child: Image.memory(
            content.bytes,
            errorBuilder: (_, _, _) => _unavailable,
          ),
        ),
      ),
      FileView.other => const Center(child: _unavailable),
    },
  );
}
