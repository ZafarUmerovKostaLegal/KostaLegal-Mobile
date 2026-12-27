import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/files/file_device.dart';
import '../../file_manager/presentation/pages/file_viewer_page.dart';
import '../domain/entities/tt_report_models.dart';
import 'tt_report_ui.dart';

Future<void> showTtPdf(
  BuildContext context, {
  required String name,
  required Future<TtReportFile> Function() build,
  required TtReportFileSaver save,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute(
    builder: (_) => FileViewerPage(
      device: const PlatformFileDevice(),
      name: name,
      size: 0,
      bytes: () async {
        final file = await build();
        return (name: file.name, bytes: Uint8List.fromList(file.bytes));
      },
      onSave: (context, loaded) => exportTtReport(
        context,
        loaded == null
            ? build()
            : Future.value(
                TtReportFile(name: loaded.name, bytes: loaded.bytes),
              ),
        save,
      ),
    ),
  ),
);
