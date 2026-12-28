import 'package:flutter/material.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/files/file_device.dart';
import '../../../../core/files/file_preview_page.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';
import '../hub_ui.dart';

class HubArchivePage extends StatefulWidget {
  const HubArchivePage({
    super.key,
    required this.repository,
    required this.device,
    required this.taskId,
    required this.file,
  });

  final HubRepository repository;
  final FileDevice device;
  final String taskId;
  final HubFile file;

  @override
  State<HubArchivePage> createState() => _HubArchivePageState();
}

class _HubArchivePageState extends State<HubArchivePage> {
  HubArchive? _archive;
  String? _error;
  int? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    HubArchive? archive;
    String? error;
    try {
      archive = await widget.repository.archive(widget.taskId, widget.file);
    } catch (e) {
      error = userErrorText(e);
    }
    if (!mounted) return;
    setState(() {
      _archive = archive;
      _error = error;
    });
  }

  Future<void> _open(HubArchiveEntry entry) async {
    if (_busy != null) return;
    setState(() {
      _busy = entry.index;
      _error = null;
    });
    HubContent? content;
    String? error;
    try {
      content = await widget.repository.archiveEntry(
        widget.taskId,
        widget.file,
        entry,
      );
    } catch (e) {
      error = userErrorText(e);
    }
    if (!mounted) return;
    setState(() {
      _busy = null;
      _error = error;
    });
    if (content case final content?) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              FilePreviewPage(content: content, device: widget.device),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final archive = _archive;
    return Scaffold(
      appBar: AppBar(title: Text(widget.file.name)),
      body: ResponsivePageBody(
        edgeToEdge: true,
        child: Builder(
          builder: (context) => ListView(
            padding: PageInsets.list(context),
            children: [
              if (_error case final error?)
                AppErrorBanner(error, onRetry: archive == null ? _load : null),
              if (archive == null)
                if (_error == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: AppSpinner()),
                  )
                else
                  const SizedBox.shrink()
              else if (archive.entries.isEmpty)
                AppEmptyState(
                  icon: Icons.folder_zip_outlined,
                  title: archive.problem.isEmpty
                      ? 'В архиве нет файлов'
                      : 'Не удалось открыть архив',
                  text: archive.problem.isEmpty ? null : archive.problem,
                )
              else
                for (final entry in archive.entries)
                  HubPanel(
                    key: ValueKey('hub-entry-${entry.index}'),
                    onTap: entry.locked || _busy != null
                        ? null
                        : () => _open(entry),
                    child: Row(
                      children: [
                        AppIcon(
                          entry.locked
                              ? Icons.lock_outline_rounded
                              : Icons.insert_drive_file_outlined,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              AppHint(
                                [
                                  if (entry.folder.isNotEmpty) entry.folder,
                                  entry.locked
                                      ? 'под паролем'
                                      : hubFileSize(entry.size),
                                ].join(' · '),
                              ),
                            ],
                          ),
                        ),
                        if (_busy == entry.index)
                          const SizedBox.square(
                            dimension: 18,
                            child: AppSpinner(strokeWidth: 2),
                          ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
