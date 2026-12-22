import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_entities.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/core/theme/app_theme.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/features/chat/server_attachment.dart';

void main() {
  testWidgets('a late attachment error cannot overwrite a newer attachment', (
    tester,
  ) async {
    final oldFile = Completer<Uint8List>();
    final newFile = Completer<Uint8List>();
    Future<Uint8List> load(int id) => id == 1 ? oldFile.future : newFile.future;

    Widget show(int id) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: ServerImage(
          attachment: ChatAttachment(
            id: id,
            fileName: 'photo-$id.png',
            contentType: 'image/png',
            sizeBytes: 3,
          ),
          width: 200,
          loadFile: load,
        ),
      ),
    );

    await tester.pumpWidget(show(1));
    await tester.pumpWidget(show(2));
    newFile.complete(Uint8List(3));
    oldFile.completeError(StateError('Stale request'));
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Повторить'), findsNothing);
  });
}
