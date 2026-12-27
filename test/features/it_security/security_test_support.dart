import 'dart:async';
import 'dart:convert';

import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/it_security/domain/security_logic.dart';
import 'package:kosta_legal/features/it_security/domain/security_models.dart';
import 'package:kosta_legal/features/it_security/domain/security_repository.dart';

const ivan = GuardUser(host: 'PC-1', account: r'KL\ivan');
const petr = GuardUser(host: 'PC-2', account: r'KL\petr');
final today = DateTime(2026, 10, 26, 18);

GuardEvent event(
  String id, {
  GuardUser user = ivan,
  GuardKind kind = GuardKind.send,
  GuardStatus status = GuardStatus.blocked,
  GuardChannel channel = GuardChannel.telegram,
  String name = 'договор.txt',
  DateTime? at,
  String target = 'Telegram',
  String note = '',
  bool hasFile = false,
}) => GuardEvent(
  id: id,
  user: user,
  kind: kind,
  status: status,
  channel: channel,
  name: name,
  at: at ?? DateTime(2026, 10, 26, 9, 15),
  folder: r'C:\Work',
  process: 'Telegram.exe',
  target: target,
  note: note,
  size: 100,
  hasFile: hasFile,
);

final journal = [
  event('e1', hasFile: true),
  event(
    'e2',
    kind: GuardKind.edit,
    status: GuardStatus.logged,
    channel: GuardChannel.fs,
    target: '',
    at: DateTime(2026, 10, 26, 9),
  ),
  event(
    'e3',
    user: petr,
    status: GuardStatus.allowed,
    channel: GuardChannel.browser,
    name: 'отчёт.pdf',
    target: 'mail.example',
    at: DateTime(2026, 10, 25, 12),
  ),
  event('e4', at: DateTime(2026, 9, 1, 8), target: 'Почта'),
  event(
    'e5',
    kind: GuardKind.clip,
    channel: GuardChannel.clip,
    name: 'Текст',
    at: DateTime(2026, 9, 1, 7),
  ),
];

const firstId = '11111111-1111-1111-1111-111111111111';
const secondId = '22222222-2222-2222-2222-222222222222';

final storedCopies = [
  StoredFile(
    id: firstId,
    name: 'договор.txt',
    user: ivan,
    size: 2048,
    at: DateTime(2026, 10, 4),
    copies: 3,
    users: const [ivan, petr],
  ),
  StoredFile(
    id: secondId,
    name: 'старый.pdf',
    user: petr,
    size: 1024,
    at: DateTime(2026, 9, 2),
  ),
];

class FakeSecurity implements SecurityRepository {
  final calls = <String>[];
  final broken = <String>{};
  final saved = <GuardLimit>[];
  List<GuardEvent> rows = journal;
  List<GuardLimit> rules = const [
    GuardLimit(megabytes: 100),
    GuardLimit(host: 'PC-1', account: r'KL\ivan', megabytes: 20),
  ];
  List<StoredFile> files = storedCopies;
  Completer<void>? gate;

  Future<T> _do<T>(String call, T Function() value) async {
    calls.add(call);
    await gate?.future;
    if (broken.any(call.startsWith)) throw ServerException('Сбой: $call');
    return value();
  }

  @override
  Future<List<GuardEvent>> events() => _do('events', () => rows);

  @override
  Future<SecurityFile> file(String eventId, String name) => _do(
    'file $eventId',
    () => (name: name, bytes: utf8.encode('Текст договора')),
  );

  @override
  Future<List<GuardLimit>> limits() => _do('limits', () => rules);

  @override
  Future<void> saveLimit(GuardLimit limit) =>
      _do('save', () => saved.add(limit));

  @override
  Future<GuardStorage> storage() => _do(
    'storage',
    () => GuardStorage(total: storedBytes(files), files: files),
  );

  @override
  Future<void> deleteFiles(List<String> ids) => _do('delete $ids', () {
    files = [
      for (final file in files)
        if (!ids.contains(file.id)) file,
    ];
  });
}

class FakeReports implements SecurityReports {
  final reports = <SecurityReport>[];
  bool broken = false;

  @override
  Future<SecurityFile> pdf(SecurityReport report) async {
    if (broken) throw StateError('pdf');
    reports.add(report);
    return (name: report.fileName, bytes: utf8.encode('%PDF'));
  }
}

class FakeUserStore implements SecurityUserStore {
  FakeUserStore([this.value]);

  String? value;

  @override
  String? read() => value;

  @override
  Future<void> write(String? userId) async => value = userId;
}
