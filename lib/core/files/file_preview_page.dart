import 'package:flutter/material.dart';

import '../error/exceptions.dart';
import '../widgets/app_controls.dart';
import '../widgets/app_icon.dart';
import 'file_device.dart';
import 'file_view.dart';
import 'office_text.dart';
import 'office_view.dart';

const _unavailable = AppEmptyState(
  icon: Icons.insert_drive_file_outlined,
  title: 'Предпросмотр недоступен',
  text: 'Скачайте файл и откройте его в подходящем приложении',
);

const _texts = {'txt', 'csv', 'log', 'md', 'json', 'xml'};
const _offices = {'docx', 'xlsx', 'pptx'};

class FilePreviewPage extends StatefulWidget {
  const FilePreviewPage({
    super.key,
    required this.content,
    required this.device,
  });

  final FileContent content;
  final FileDevice device;

  @override
  State<FilePreviewPage> createState() => _FilePreviewPageState();
}

class _FilePreviewPageState extends State<FilePreviewPage> {
  late final Widget _body = _build();

  Widget _build() {
    final content = widget.content;
    switch (fileViewOf(content.bytes)) {
      case FileView.pdf:
        return widget.device.pdf(content);
      case FileView.image:
        return InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: Image.memory(
              content.bytes,
              errorBuilder: (_, _, _) => _unavailable,
            ),
          ),
        );
      case FileView.other:
        final extension = content.name.split('.').last.toLowerCase();
        if (_texts.contains(extension)) {
          return PlainTextView(text: decodeFileText(content.bytes));
        }
        final parts = _offices.contains(extension)
            ? readOfficeText(content.bytes)
            : null;
        return parts == null
            ? const Center(child: _unavailable)
            : OfficeView(parts: parts);
    }
  }

  Future<void> _save() async {
    try {
      final saved = await widget.device.save(widget.content);
      if (mounted && saved) context.showAppMessage('Файл сохранён');
    } catch (e) {
      if (mounted) context.showAppMessage(userErrorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.content.name),
      actions: [
        IconButton(
          tooltip: 'Скачать',
          onPressed: _save,
          icon: const AppIcon(Icons.download_rounded),
        ),
      ],
    ),
    body: SafeArea(top: false, child: _body),
  );
}
