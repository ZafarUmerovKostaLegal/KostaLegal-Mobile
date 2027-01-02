import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/widgets/adaptive_controls.dart';
import '../../../../../../core/widgets/app_icon.dart';
import '../../../../domain/entities/chat_entities.dart';
import '../../../../domain/repositories/chat_repository.dart';
import '../../core/files/file_service.dart';
import '../../core/format.dart';

class _AttachmentLoader extends StatefulWidget {
  const _AttachmentLoader({
    required this.attachment,
    required this.builder,
    this.eager = true,
    this.loadFile,
  });

  final ChatAttachment attachment;
  final bool eager;

  final Future<Uint8List> Function(int attachmentId)? loadFile;
  final Widget Function(
    BuildContext context,
    Uint8List? bytes,
    bool loading,
    bool error,
    Future<Uint8List?> Function() load,
  )
  builder;

  @override
  State<_AttachmentLoader> createState() => _AttachmentLoaderState();
}

class _AttachmentLoaderState extends State<_AttachmentLoader> {
  Uint8List? _bytes;
  bool _loading = false;
  bool _error = false;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    if (widget.eager) _load();
  }

  @override
  void didUpdateWidget(covariant _AttachmentLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attachment.id != widget.attachment.id) {
      _bytes = null;
      if (widget.eager) _load();
    }
  }

  Future<Uint8List?> _load() async {
    if (_bytes != null) return _bytes;
    final version = ++_version;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final load =
          widget.loadFile ?? context.read<ChatRepository>().getAttachmentFile;
      final bytes = await load(widget.attachment.id);
      if (!mounted || version != _version) return null;
      setState(() {
        _bytes = bytes;
        _loading = false;
      });
      return bytes;
    } catch (_) {
      if (!mounted || version != _version) return null;
      setState(() {
        _error = true;
        _loading = false;
      });
      return null;
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _bytes, _loading, _error, _load);
}

class ServerImage extends StatelessWidget {
  const ServerImage({
    super.key,
    required this.attachment,
    required this.width,
    this.loadFile,
  });

  final ChatAttachment attachment;
  final double width;
  final Future<Uint8List> Function(int attachmentId)? loadFile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final height = width * 0.66;
    return _AttachmentLoader(
      attachment: attachment,
      loadFile: loadFile,
      builder: (context, bytes, loading, error, load) {
        final Widget body;
        if (bytes != null) {
          body = Image.memory(
            bytes,
            width: width,
            height: height,
            fit: BoxFit.cover,
            cacheWidth: (width * 2).round(),
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _placeholder(scheme, width, height),
          );
        } else if (error) {
          body = Container(
            width: width,
            height: height,
            color: scheme.onSurface.withValues(alpha: 0.06),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(
                  Icons.broken_image_outlined,
                  color: scheme.onSurfaceVariant,
                ),
                TextButton(onPressed: load, child: const Text('Повторить')),
              ],
            ),
          );
        } else {
          body = Container(
            width: width,
            height: height,
            color: scheme.onSurface.withValues(alpha: 0.06),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 22,
              height: 22,
              child: AppSpinner(strokeWidth: 2),
            ),
          );
        }
        return GestureDetector(
          onTap: bytes == null
              ? null
              : () => _openViewer(context, bytes, attachment.fileName),
          child: ClipRRect(borderRadius: BorderRadius.circular(8), child: body),
        );
      },
    );
  }

  static Widget _placeholder(ColorScheme scheme, double w, double h) =>
      Container(
        width: w,
        height: h,
        color: scheme.onSurface.withValues(alpha: 0.06),
        child: AppIcon(
          Icons.image_outlined,
          size: 40,
          color: scheme.onSurfaceVariant,
        ),
      );

  static void _openViewer(BuildContext context, Uint8List bytes, String name) {
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black.withValues(alpha: 0.92),
        pageBuilder: (context, _, _) => _ImageViewer(bytes: bytes, name: name),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }
}

class _ImageViewer extends StatelessWidget {
  const _ImageViewer({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(name, style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'Сохранить',
            icon: const AppIcon(Icons.download_rounded),
            onPressed: () => FileService.save(name, bytes),
          ),
        ],
      ),
      body: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Center(
          child: InteractiveViewer(
            maxScale: 5,
            child: Image.memory(
              bytes,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const AppIcon(
                Icons.broken_image_outlined,
                size: 48,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ServerFile extends StatelessWidget {
  const ServerFile({
    super.key,
    required this.attachment,
    required this.fg,
    required this.meta,
    required this.accent,
    this.loadFile,
  });

  final ChatAttachment attachment;
  final Future<Uint8List> Function(int attachmentId)? loadFile;
  final Color fg;
  final Color meta;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return _AttachmentLoader(
      attachment: attachment,
      eager: false,
      loadFile: loadFile,
      builder: (context, bytes, loading, error, load) {
        Future<void> download() async {
          final messenger = ScaffoldMessenger.of(context);
          final data = await load();
          if (data == null) {
            messenger.showSnackBar(
              const SnackBar(content: Text('Не удалось загрузить файл')),
            );
            return;
          }
          await FileService.save(attachment.fileName, data);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: loading ? null : download,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: loading
                    ? Padding(
                        padding: const EdgeInsets.all(11),
                        child: AppSpinner(strokeWidth: 2, color: accent),
                      )
                    : AppIcon(
                        error
                            ? Icons.error_outline_rounded
                            : Icons.description_outlined,
                        color: accent,
                        size: 21,
                      ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      attachment.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      error
                          ? 'Не удалось загрузить'
                          : formatBytes(attachment.sizeBytes),
                      style: TextStyle(color: meta, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
