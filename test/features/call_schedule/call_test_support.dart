import 'dart:async';
import 'dart:typed_data';

import 'package:kosta_legal/features/call_schedule/domain/call_logic.dart';
import 'package:kosta_legal/features/call_schedule/domain/call_models.dart';
import 'package:kosta_legal/features/call_schedule/domain/call_repository.dart';
import 'package:kosta_legal/features/call_schedule/presentation/call_device.dart';

final callToday = DateTime(2026, 5, 14);

final standup = CallEvent(
  id: 'e1',
  title: 'Созвон с клиентом',
  start: DateTime(2026, 5, 14, 10),
  minutes: 90,
  place: 'Переговорная',
  participants: const ['Иван (ivan@example.test)'],
  description: 'Повестка',
  links: const [
    CallLink('https://zoom.us/j/1', 'zoom'),
    CallLink('http://example.test/room', 'other'),
  ],
);
final later = CallEvent(
  id: 'e2',
  title: 'Планёрка',
  start: DateTime(2026, 5, 20, 9),
  minutes: 30,
);

class FakeCallRepository implements CallRepository {
  CallMailbox box = const CallMailbox(
    address: 'calls@example.test',
    calendars: [
      CallCalendar(id: 'b', name: 'Birthdays'),
      CallCalendar(id: 'k', name: 'KostaLegal calls'),
    ],
  );
  List<CallEvent> list = [later, standup];
  Map<String, int> counts = {'2026-05-14': 1};
  List<CallDayFile> dayFiles = const [
    CallDayFile(id: 'f1', name: 'agenda.pdf', size: 2048, uploadedBy: 7),
    CallDayFile(id: 'f2', name: 'foreign.pdf', size: 10, uploadedBy: 8),
  ];
  Object? failure;
  Object? countsFailure;
  final gates = <String, Completer<void>>{};
  final calls = <String>[];
  final created = <(CallDraft, String)>[];

  Future<T> _run<T>(String call, T Function() body) async {
    calls.add(call);
    final error = failure;
    if (error != null) throw error;
    return body();
  }

  @override
  Future<CallMailbox> mailbox() => _run('mailbox', () => box);

  @override
  Future<List<CallEvent>> events({
    required DateTime from,
    required DateTime to,
    required String calendarId,
  }) async {
    final key = callYmd(from);
    final result = await _run('events $key ${callYmd(to)} $calendarId', () {
      return [
        for (final event in list)
          if (!event.start.isBefore(from) && event.start.isBefore(to)) event,
      ];
    });
    await gates[key]?.future;
    return result;
  }

  @override
  Future<void> create(CallDraft draft, {required String calendarId}) =>
      _run('create', () {
        created.add((draft, calendarId));
        list = [
          ...list,
          CallEvent(id: 'new', title: draft.subject, start: draft.start),
        ];
      });

  @override
  Future<Map<String, int>> fileCounts(DateTime from, DateTime to) async {
    final error = countsFailure;
    if (error != null) throw error;
    return counts;
  }

  @override
  Future<List<CallDayFile>> files(DateTime day) =>
      _run('files ${callYmd(day)}', () => dayFiles);

  @override
  Future<CallDayFile> uploadFile(DateTime day, CallLocalFile file) => _run(
    'upload ${callYmd(day)} ${file.name}',
    () => CallDayFile(id: 'new', name: file.name, size: 5, uploadedBy: 7),
  );

  @override
  Future<CallDocument> downloadFile(DateTime day, CallDayFile file) =>
      _run('download ${file.id}', () => (name: file.name, bytes: Uint8List(3)));

  @override
  Future<void> deleteFile(DateTime day, String id) => _run('delete $id', () {});
}

class FakeCallDevice extends CallDevice {
  final opened = <Uri>[];
  final saved = <String>[];
  bool opens = true;

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return opens;
  }

  @override
  Future<CallLocalFile?> pickFile() async => (path: '/x', name: 'notes.txt');

  @override
  Future<bool> save(CallDocument document) async {
    saved.add(document.name);
    return true;
  }
}
