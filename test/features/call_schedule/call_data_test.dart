import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/call_schedule/data/call_parsers.dart';
import 'package:kosta_legal/features/call_schedule/data/call_repository_impl.dart';
import 'package:kosta_legal/features/call_schedule/domain/call_models.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

Map<String, Object?> _event([Map<String, Object?> extra = const {}]) => {
  'id': 'e1',
  'subject': ' Созвон ',
  'start': {'dateTime': '2026-05-14T05:00:00.0000000', 'timeZone': 'UTC'},
  'end': {'dateTime': '2026-05-14T06:30:00.0000000', 'timeZone': 'UTC'},
  ...extra,
};

void main() {
  test('UTC times are shown in the time of the phone', () {
    final event = parseCallEvent(_event())!;
    expect(event.title, 'Созвон');
    expect(event.start, DateTime.utc(2026, 5, 14, 5).toLocal());
    expect(event.start.isUtc, isFalse);
    expect(event.minutes, 90);
    expect(event.allDay, isFalse);
  });

  test('times in another zone are kept as written', () {
    const zone = 'West Asia Standard Time';
    final event = parseCallEvent(
      _event({
        'start': {'dateTime': '2026-05-14T10:00:00.0000000', 'timeZone': zone},
        'end': {'dateTime': '2026-05-14T09:00:00.0000000', 'timeZone': zone},
      }),
    )!;
    expect(event.start, DateTime(2026, 5, 14, 10));
    expect(event.minutes, 0);
  });

  test('a whole day stays on its own date', () {
    final event = parseCallEvent(
      _event({
        'start': {'dateTime': '2026-05-14T00:00:00', 'timeZone': 'UTC'},
        'end': {'dateTime': '2026-05-15T00:00:00', 'timeZone': 'UTC'},
      }),
    )!;
    expect(event.allDay, isTrue);
    expect(event.start, DateTime(2026, 5, 14));
  });

  test('broken rows are skipped and empty subjects are named', () {
    final events = parseCallEvents({
      'events': [
        null,
        {'subject': 'без id'},
        _event({
          'start': {'dateTime': 'never'},
        }),
        _event({'subject': ''}),
      ],
    });
    expect(events.single.title, 'Без темы');
    expect(parseCallEvents('x'), isEmpty);
  });

  test('the body becomes text and links are found inside it', () {
    final event = parseCallEvent(
      _event({
        'body': {
          'content':
              '<style>p{}</style><p>Повестка&nbsp;&amp; <b>итоги</b> &#8212; '
              '&lt;важно&gt;</p><p><a href="https://meet.google.com/abc">Вход'
              '</a> https://acme.webex.com/meet/x</p>',
        },
        'onlineMeeting': {'joinUrl': 'https://teams.microsoft.com/l/1'},
        'webLink': 'https://outlook.office.com/calendar/1',
        'location': {'displayName': 'Офис'},
        'attendees': [
          {
            'emailAddress': {'name': 'Иван', 'address': 'ivan@example.test'},
          },
          {
            'emailAddress': {'address': 'only@example.test'},
          },
          {'emailAddress': <String, Object?>{}},
        ],
      }),
    )!;
    expect(
      event.description,
      'Повестка & итоги — <важно>\nВход https://acme.webex.com/meet/x',
    );
    expect(event.links, const [
      CallLink('https://teams.microsoft.com/l/1', 'teams'),
      CallLink('https://meet.google.com/abc', 'meet'),
      CallLink('https://acme.webex.com/meet/x', 'webex'),
      CallLink('https://outlook.office.com/calendar/1', 'other'),
    ]);
    expect(event.place, 'Офис');
    expect(event.participants, [
      'Иван (ivan@example.test)',
      'only@example.test',
    ]);
  });

  test('links prepared by the server win, the main one goes first', () {
    final event = parseCallEvent(
      _event({
        'meetingJoinUrl': 'https://teams.microsoft.com/l/main',
        'meetingLinks': [
          {'url': 'https://zoom.us/j/9', 'kind': 'zoom'},
          {'url': 'https://teams.microsoft.com/l/main', 'kind': 'teams'},
          {'url': ' '},
          {'url': 'https://a.test', 'kind': ''},
        ],
        'body': {'content': 'https://meet.google.com/ignored'},
      }),
    )!;
    expect(event.links, const [
      CallLink('https://teams.microsoft.com/l/main', 'teams'),
      CallLink('https://zoom.us/j/9', 'zoom'),
      CallLink('https://a.test', 'other'),
    ]);
  });

  test('requests follow the server contract', () async {
    final requests = <http.BaseRequest>[];
    final bodies = <String>[];
    final repository = CallRepositoryImpl(
      apiClient: ApiClient(
        sessionTokens: _Tokens(),
        gatewayBase: () => 'https://example.test',
        httpClient: MockClient((request) async {
          requests.add(request);
          bodies.add(request.body);
          final path = request.url.path;
          final Object? answer = switch (path) {
            _ when path.endsWith('/calendars') => {
              'mailbox': 'calls@example.test',
              'calendars': [
                {'id': 'k', 'name': 'Kosta'},
                {'id': 'n'},
              ],
            },
            _ when path.endsWith('/files-counts') => {
              'counts': {'2026-05-14': 2, '2026-05-15': 0},
            },
            _ when path.endsWith('/files') && request.method == 'GET' => [
              {'id': 'f1', 'originalName': 'a.pdf', 'sizeBytes': 5},
            ],
            _ when path.endsWith('/files') => {
              'id': 'f2',
              'originalName': 'b.txt',
              'uploadedByUserId': 7,
            },
            _ => {'events': <Object?>[]},
          };
          return http.Response(jsonEncode(answer), 200);
        }),
      ),
    );
    final day = DateTime(2026, 5, 14);

    final mailbox = await repository.mailbox();
    expect(mailbox.address, 'calls@example.test');
    expect(mailbox.calendars.last, const CallCalendar(id: 'n', name: 'n'));

    final from = DateTime(2026, 5);
    await repository.events(from: from, to: DateTime(2026, 6), calendarId: 'k');
    expect(requests.last.url.queryParameters, {
      'start': from.toUtc().toIso8601String(),
      'end': DateTime(2026, 6).toUtc().toIso8601String(),
      'calendarId': 'k',
    });

    final draft = CallDraft(
      subject: ' Тема ',
      start: DateTime(2026, 5, 14, 10),
      end: DateTime(2026, 5, 14, 11),
    );
    await repository.create(draft, calendarId: 'default');
    expect(jsonDecode(bodies.last), {
      'subject': 'Тема',
      'start': draft.start.toUtc().toIso8601String(),
      'end': draft.end.toUtc().toIso8601String(),
      'body': null,
      'meetingUrl': null,
      'calendarId': null,
      'timeZone': 'UTC',
    });

    expect(await repository.fileCounts(from, DateTime(2026, 5, 31)), {
      '2026-05-14': 2,
    });
    expect(requests.last.url.queryParameters, {
      'from': '2026-05-01',
      'to': '2026-05-31',
    });
    expect((await repository.files(day)).single.name, 'a.pdf');

    final folder = await Directory.systemTemp.createTemp('call');
    addTearDown(() => folder.delete(recursive: true));
    final local = File('${folder.path}/b.txt')..writeAsStringSync('hello');
    final uploaded = await repository.uploadFile(day, (
      path: local.path,
      name: 'b.txt',
    ));
    expect(uploaded.uploadedBy, 7);
    expect(bodies.last, contains('name="file"'));

    await repository.downloadFile(day, const CallDayFile(id: 'f/1', name: 'a'));
    expect(
      requests.last.url.path,
      '/api/v1/call-schedule/days/2026-05-14/files/f%2F1/file',
    );
    await repository.deleteFile(day, 'f1');
    expect(requests.last.method, 'DELETE');
    expect(
      requests.last.url.path,
      '/api/v1/call-schedule/days/2026-05-14/files/f1',
    );
  });
}
