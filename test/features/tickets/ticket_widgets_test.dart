import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/tickets/domain/entities/ticket.dart';
import 'package:kosta_legal/features/tickets/domain/entities/ticket_write.dart';
import 'package:kosta_legal/features/tickets/presentation/bloc/ticket_detail_bloc.dart';
import 'package:kosta_legal/features/tickets/presentation/widgets/ticket_create_sheet.dart';
import 'package:kosta_legal/features/tickets/presentation/widgets/ticket_detail_content.dart';

import 'ticket_bloc_test.dart' show sample;

void main() {
  testWidgets(
    'creation validates, handles single pick cancellation and retries submit',
    (tester) async {
      var pickerCalls = 0;
      final submissions =
          <(String, String, String, String, String?, String?)>[];
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showTicketCreateSheet(
                    context: context,
                    priorities: const [
                      TicketLookupItem(value: 'medium', label: 'Средний'),
                    ],
                    pickAttachment: () async => switch (++pickerCalls) {
                      1 => throw ServerException('picker failed'),
                      2 => null,
                      _ => (path: 'path/scan.pdf', name: 'scan.pdf'),
                    },
                    onSubmit:
                        ({
                          required theme,
                          required description,
                          required category,
                          required priority,
                          attachmentPath,
                          attachmentFileName,
                        }) async {
                          submissions.add((
                            theme,
                            description,
                            category,
                            priority,
                            attachmentPath,
                            attachmentFileName,
                          ));
                          if (submissions.length == 1) {
                            throw ServerException('server rejected ticket');
                          }
                        },
                  );
                },
                child: const Text('Open sheet'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();
      final submit = find.text('Создать тикет');
      final pick = find.text('Выбрать файл');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Заполните тему и описание'), findsOneWidget);
      expect(submissions, isEmpty);

      await tester.ensureVisible(pick);
      await tester.tap(pick);
      await tester.pumpAndSettle();
      expect(find.textContaining('picker failed'), findsOneWidget);
      await tester.tap(pick);
      await tester.pumpAndSettle();
      expect(find.text('scan.pdf'), findsNothing);
      await tester.tap(pick);
      await tester.pumpAndSettle();
      expect(find.text('scan.pdf'), findsOneWidget);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), ' Printer ');
      await tester.enterText(fields.at(1), ' Jam ');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.textContaining('server rejected ticket'), findsOneWidget);
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(
        submissions,
        List.filled(2, (
          'Printer',
          'Jam',
          'Техника',
          'medium',
          'path/scan.pdf',
          'scan.pdf',
        )),
      );
      expect(result, isTrue);
      expect(pickerCalls, 3);
    },
  );

  testWidgets(
    'detail save sends the single picked file and keeps edits on failure',
    (tester) async {
      final submitted = <UpdateTicketInput>[];
      final ready = TicketDetailReady(
        uuid: sample.uuid,
        meId: 7,
        role: null,
        ticket: sample,
        comments: const [],
        statuses: const [],
        priorities: const [],
        displayNames: const {},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TicketDetailContent(
              ready: ready,
              pickAttachment: () async =>
                  (path: 'path/edit.png', name: 'edit.png'),
              onSave: (draft) async {
                submitted.add(draft);
                if (submitted.length == 1) throw ServerException('save failed');
              },
              onStatusChanged: (_) {},
              onComment: (_) {},
              onRefresh: () async {},
              actions: TicketDetailActions(
                partners: () async => const [],
                submit: (_) async {},
                approve: () async {},
                reject: (_) async {},
                attachment: (_) => throw StateError('no file'),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));
      await tester.tap(find.text('Редактировать'));
      await tester.pump(const Duration(milliseconds: 450));
      final pick = find.text('Прикрепить файл');
      await tester.dragUntilVisible(
        pick,
        find.byType(ListView),
        const Offset(0, -250),
      );
      await tester.pump(const Duration(milliseconds: 450));
      await tester.tap(pick);
      await tester.pump();
      expect(find.text('edit.png'), findsOneWidget);
      final save = find.text('Сохранить');
      await tester.dragUntilVisible(
        save,
        find.byType(ListView),
        const Offset(0, 250),
      );
      await tester.tap(save);
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.textContaining('save failed'), findsOneWidget);
      expect(save, findsOneWidget);
      await tester.tap(save);
      await tester.pump();
      expect(submitted, hasLength(2));
      expect(submitted.last.attachmentFileName, 'edit.png');
      expect(submitted.last.attachmentPath, 'path/edit.png');
    },
  );
}
