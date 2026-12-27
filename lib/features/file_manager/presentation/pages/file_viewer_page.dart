import 'package:flutter/material.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/files/file_device.dart';
import '../../../../core/files/office_text.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';
import '../files_ui.dart';

Future<void> openFile(BuildContext context, FilesEnv env, FileRef file) =>
    Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) => FileViewerPage(
          device: env.device,
          contents: env.contents,
          name: file.name,
          size: file.size,
          file: file,
          bytes: () => env.contents.content(file, inline: true),
          onSave: file.canSave
              ? (context, _) => downloadFile(context, env, file)
              : null,
        ),
      ),
    );

typedef FileSaver = void Function(BuildContext context, FileBytes? loaded);

class FileViewerPage extends StatefulWidget {
  const FileViewerPage({
    super.key,
    required this.device,
    this.contents,
    required this.name,
    required this.size,
    required this.bytes,
    this.file,
    this.onSave,
  });

  final FileDevice device;
  final FileContents? contents;
  final String name;
  final int size;
  final Future<FileBytes> Function() bytes;
  final FileRef? file;
  final FileSaver? onSave;

  @override
  State<FileViewerPage> createState() => _FileViewerPageState();
}

class _FileViewerPageState extends State<FileViewerPage> {
  late final FilePreview _mode = switch (filePreviewOf(
    widget.name,
    widget.size,
  )) {
    FilePreview.archive ||
    FilePreview.mail when widget.file == null => FilePreview.none,
    final mode => mode,
  };
  Object? _data;
  FileBytes? _loaded;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_mode == FilePreview.none) return;
    if (_error != null) setState(() => _error = null);
    try {
      final contents = widget.contents;
      final file = widget.file;
      final Object? data;
      if (_mode == FilePreview.archive) {
        data = await contents!.archive(file!);
      } else if (_mode == FilePreview.mail) {
        data = await contents!.mail(file!);
      } else {
        final loaded = _loaded ?? await widget.bytes();
        _loaded = loaded;
        data = switch (_mode) {
          FilePreview.office => readOfficeText(loaded.bytes),
          FilePreview.text => decodeFileText(loaded.bytes),
          _ => loaded,
        };
      }
      if (!mounted) return;
      setState(() {
        _data = data;
        if (data == null) _error = 'Не удалось прочитать документ';
      });
    } catch (e) {
      if (mounted) setState(() => _error = userErrorText(e));
    }
  }

  void _openInner(String name, int size, Future<FileBytes> Function() bytes) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => FileViewerPage(
            device: widget.device,
            name: name,
            size: size,
            bytes: bytes,
            onSave: widget.onSave == null
                ? null
                : (context, loaded) => _saveInner(context, loaded, size, bytes),
          ),
        ),
      );

  Future<void> _saveInner(
    BuildContext context,
    FileBytes? loaded,
    int size,
    Future<FileBytes> Function() bytes,
  ) async {
    if (loaded == null && size > fileMemoryLimit) {
      context.showAppMessage('Файл слишком большой — скачайте архив целиком');
      return;
    }
    try {
      final content = loaded ?? await bytes();
      if (context.mounted) await saveFile(context, widget.device, content);
    } catch (e) {
      if (context.mounted) context.showAppMessage(userErrorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final save = widget.onSave;
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        actions: [
          if (save != null)
            IconButton(
              tooltip: 'Скачать',
              onPressed: () => save(context, _loaded),
              icon: const AppIcon(Icons.download_rounded),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _mode == FilePreview.none
            ? _unavailable()
            : _error != null
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: [AppErrorBanner(_error!, onRetry: _load)],
              )
            : switch (data) {
                null => const Center(child: AppSpinner()),
                final ArchiveView archive => _Archive(
                  archive: archive,
                  onOpen: (entry) => _openInner(
                    entry.path.split('/').last,
                    entry.size,
                    () => widget.contents!.entry(widget.file!, entry),
                  ),
                ),
                final MailView mail => _Mail(
                  mail: mail,
                  onOpen: (attachment) => _openInner(
                    attachment.name,
                    attachment.size,
                    () => widget.contents!.attachment(widget.file!, attachment),
                  ),
                ),
                final List<OfficePart> parts => _Office(parts: parts),
                final String text => SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: SelectableText(
                    text,
                    style: const TextStyle(fontSize: 14, height: 1.45),
                  ),
                ),
                _ => _bytes(_loaded!),
              },
      ),
    );
  }

  Widget _bytes(FileBytes content) => fileKindOf(widget.name) == FileKind.pdf
      ? widget.device.pdf(content)
      : InteractiveViewer(
          maxScale: 6,
          child: Center(
            child: Image.memory(
              content.bytes,
              errorBuilder: (_, _, _) => _unavailable(),
            ),
          ),
        );

  Widget _unavailable() {
    final save = widget.onSave;
    return Center(
      child: AppEmptyState(
        icon: fileKindIcon(fileKindOf(widget.name)),
        title: 'Предпросмотр недоступен',
        text: save == null
            ? 'Этот файл можно посмотреть в веб-версии. Скачивать его могут '
                  'только управляющие делом.'
            : 'Скачайте файл и откройте его в подходящем приложении',
        action: save == null
            ? null
            : FilledButton(
                onPressed: () => save(context, _loaded),
                child: const Text('Скачать'),
              ),
      ),
    );
  }
}

class _Archive extends StatefulWidget {
  const _Archive({required this.archive, required this.onOpen});

  final ArchiveView archive;
  final ValueChanged<ArchiveEntry> onOpen;

  @override
  State<_Archive> createState() => _ArchiveState();
}

class _ArchiveState extends State<_Archive> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final archive = widget.archive;
    if (archive.problem.isNotEmpty) {
      return Center(
        child: AppEmptyState(
          icon: Icons.folder_zip_outlined,
          title: 'Не удалось открыть архив',
          text: archive.problem,
        ),
      );
    }
    final query = _search.text.trim();
    final files = [
      for (final entry in archive.entries)
        if (!entry.folder && (query.isEmpty || fileMatches(entry.path, query)))
          entry,
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: AppSearchField(
            controller: _search,
            hint: 'Поиск в архиве',
            onChanged: (_) => setState(() {}),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AppHint(
            joinFacts([
              'Файлов: ${files.length}',
              '${fileSizeLabel(archive.size)} в распакованном виде',
              if (archive.truncated)
                'показаны первые ${archive.entries.length} из ${archive.total}',
            ]),
          ),
        ),
        Expanded(
          child: files.isEmpty
              ? const Center(child: AppHint('Файлов нет'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: files.length,
                  itemBuilder: (context, index) {
                    final entry = files[index];
                    final slash = entry.path.lastIndexOf('/');
                    return FileRow(
                      leading: FileBadge(kind: fileKindOf(entry.path)),
                      title: entry.path.substring(slash + 1),
                      subtitle: joinFacts([
                        fileSizeLabel(entry.size),
                        if (slash > 0) entry.path.substring(0, slash),
                      ]),
                      tags: [
                        if (entry.encrypted)
                          const AppTag(
                            label: 'Защищён паролем',
                            color: filesAmber,
                          ),
                      ],
                      onTap: entry.encrypted
                          ? null
                          : () => widget.onOpen(entry),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _Mail extends StatelessWidget {
  const _Mail({required this.mail, required this.onOpen});

  final MailView mail;
  final ValueChanged<MailAttachment> onOpen;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(
        mail.subject.isEmpty ? '(без темы)' : mail.subject,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      for (final (label, value) in [
        ('От', mail.from),
        ('Кому', mail.to),
        ('Копия', mail.cc),
        ('Дата', mail.date),
      ])
        if (value.isNotEmpty) FactRow(label: label, value: value),
      for (final attachment in mail.attachments)
        FileRow(
          leading: FileBadge(kind: fileKindOf(attachment.name)),
          title: attachment.name,
          subtitle: fileSizeLabel(attachment.size),
          onTap: () => onOpen(attachment),
        ),
      const SizedBox(height: 14),
      SelectableText(
        mail.text.isEmpty ? 'В письме нет текста' : mail.text,
        style: const TextStyle(fontSize: 14, height: 1.45),
      ),
    ],
  );
}

class FactRow extends StatelessWidget {
  const FactRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 112, child: AppHint(label)),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Office extends StatefulWidget {
  const _Office({required this.parts});

  final List<OfficePart> parts;

  @override
  State<_Office> createState() => _OfficeState();
}

class _OfficeState extends State<_Office> {
  int _part = 0;

  @override
  Widget build(BuildContext context) {
    final parts = widget.parts;
    final rows = parts.isEmpty ? const <List<String>>[] : parts[_part].rows;
    final columns = rows.fold(
      0,
      (max, row) => row.length > max ? row.length : max,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: AppHint(
            rows.length >= officeRowLimit
                ? 'Упрощённый просмотр: текст без оформления, показано начало'
                : 'Упрощённый просмотр: текст без оформления',
          ),
        ),
        if (parts.length > 1)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final (index, part) in parts.indexed)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(part.title),
                      selected: index == _part,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _part = index),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: rows.isEmpty
              ? const Center(child: AppHint('Здесь пусто'))
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = columns > 3;
                    final list = ListView.builder(
                      key: ValueKey(_part),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: rows.length,
                      itemBuilder: (context, index) =>
                          _row(context, rows[index], wide ? columns : 0),
                    );
                    if (!wide) return SelectionArea(child: list);
                    final width = 32 + columns * 140.0;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: width > constraints.maxWidth
                            ? width
                            : constraints.maxWidth,
                        child: list,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, List<String> cells, int columns) {
    const style = TextStyle(fontSize: 14, height: 1.45);
    if (cells.length == 1 && columns == 0) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(cells.single, style: style),
      );
    }
    final line = BorderSide(
      color: Theme.of(context).colorScheme.outlineVariant,
    );
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: line)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < (columns == 0 ? cells.length : columns); i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 6, 8, 6),
                child: Text(
                  i < cells.length ? cells[i] : '',
                  style: style.copyWith(fontSize: 13),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
