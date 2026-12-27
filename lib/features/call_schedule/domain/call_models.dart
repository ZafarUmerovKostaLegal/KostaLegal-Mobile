import 'dart:typed_data';

import 'package:equatable/equatable.dart';

class CallCalendar extends Equatable {
  const CallCalendar({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}

class CallMailbox extends Equatable {
  const CallMailbox({this.address = '', this.calendars = const []});

  final String address;
  final List<CallCalendar> calendars;

  @override
  List<Object?> get props => [address, calendars];
}

class CallLink extends Equatable {
  const CallLink(this.url, this.kind);

  final String url;
  final String kind;

  @override
  List<Object?> get props => [url, kind];
}

class CallEvent extends Equatable {
  const CallEvent({
    required this.id,
    required this.title,
    required this.start,
    this.minutes = 0,
    this.allDay = false,
    this.place = '',
    this.participants = const [],
    this.description = '',
    this.links = const [],
  });

  final String id;
  final String title;
  final DateTime start;
  final int minutes;
  final bool allDay;
  final String place;
  final List<String> participants;
  final String description;
  final List<CallLink> links;

  @override
  List<Object?> get props => [
    id,
    title,
    start,
    minutes,
    allDay,
    place,
    participants,
    description,
    links,
  ];
}

class CallDraft extends Equatable {
  const CallDraft({
    required this.subject,
    required this.start,
    required this.end,
    this.note = '',
  });

  final String subject;
  final DateTime start;
  final DateTime end;
  final String note;

  @override
  List<Object?> get props => [subject, start, end, note];
}

class CallDayFile extends Equatable {
  const CallDayFile({
    required this.id,
    required this.name,
    this.size = 0,
    this.uploadedBy = 0,
  });

  final String id;
  final String name;
  final int size;
  final int uploadedBy;

  @override
  List<Object?> get props => [id, name, size, uploadedBy];
}

typedef CallLocalFile = ({String path, String name});
typedef CallDocument = ({String name, Uint8List bytes});
