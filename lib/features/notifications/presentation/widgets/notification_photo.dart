import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';

class NotificationPhoto extends StatefulWidget {
  const NotificationPhoto({super.key, required this.path, required this.load});

  final String path;
  final Future<Uint8List> Function(String path) load;

  @override
  State<NotificationPhoto> createState() => _NotificationPhotoState();
}

class _NotificationPhotoState extends State<NotificationPhoto> {
  late var _bytes = widget.load(widget.path);

  void _retry() => setState(() {
    _bytes = widget.load(widget.path);
  });

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _bytes,
    builder: (context, snapshot) {
      final failure = AppErrorBanner(
        'Не удалось загрузить фото',
        onRetry: _retry,
      );
      if (snapshot.connectionState != ConnectionState.done) {
        return const SizedBox(height: 160, child: Center(child: AppSpinner()));
      }
      final bytes = snapshot.data;
      if (bytes == null) return failure;
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.memory(
          bytes,
          semanticLabel: 'Фото к уведомлению',
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => failure,
        ),
      );
    },
  );
}
