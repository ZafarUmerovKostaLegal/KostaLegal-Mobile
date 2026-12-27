import 'dart:typed_data';

import 'package:equatable/equatable.dart';

typedef SecurityFile = ({String name, Uint8List bytes});

enum GuardKind {
  send('send', 'Отправка'),
  clip('clip', 'Буфер обмена'),
  copy('copy', 'Копирование'),
  edit('edit', 'Документ изменён'),
  created('new', 'Создан'),
  open('open', 'Подключение'),
  access('access', 'Доступ');

  const GuardKind(this.code, this.label);

  final String code;
  final String label;
}

enum GuardStatus {
  blocked('blocked', 'Заблокировано', 'Заблокировано'),
  allowed('allowed', 'Разрешено', 'Разрешено'),
  logged('logged', 'Записано', 'Действия с файлами');

  const GuardStatus(this.code, this.label, this.filterLabel);

  final String code;
  final String label;
  final String filterLabel;
}

enum GuardChannel {
  telegram('telegram', 'Telegram'),
  browser('browser', 'Браузер'),
  clip('clip', 'Буфер обмена'),
  net('net', 'Сеть и RDP'),
  fs('fs', 'Файловая система');

  const GuardChannel(this.code, this.label);

  final String code;
  final String label;
}

class GuardUser extends Equatable {
  const GuardUser({required this.host, required this.account});

  final String host;
  final String account;

  String get id => '$host|$account';

  String get login => account.substring(account.lastIndexOf(r'\') + 1);

  String get fullName => host.isEmpty ? login : '$host\\$login';

  @override
  List<Object?> get props => [host, account];
}

class GuardEvent extends Equatable {
  const GuardEvent({
    required this.id,
    required this.user,
    required this.kind,
    required this.status,
    required this.channel,
    required this.name,
    this.at,
    this.folder = '',
    this.process = '',
    this.target = '',
    this.note = '',
    this.size = 0,
    this.hasFile = false,
  });

  final String id;
  final GuardUser user;
  final GuardKind kind;
  final GuardStatus status;
  final GuardChannel channel;
  final String name;
  final DateTime? at;
  final String folder;
  final String process;
  final String target;
  final String note;
  final int size;
  final bool hasFile;

  bool get blocked => status == GuardStatus.blocked;

  bool get blockedSend => blocked && kind == GuardKind.send;

  @override
  List<Object?> get props => [
    id,
    user,
    kind,
    status,
    channel,
    name,
    at,
    folder,
    process,
    target,
    note,
    size,
    hasFile,
  ];
}

class GuardLimit extends Equatable {
  const GuardLimit({
    this.host = everyone,
    this.account = everyone,
    required this.megabytes,
  });

  static const everyone = '*';

  final String host;
  final String account;
  final int? megabytes;

  bool matches(GuardUser? user) =>
      host == _part(user?.host) && account == _part(user?.account);

  static String _part(String? value) =>
      value == null || value.isEmpty ? everyone : value;

  factory GuardLimit.of(GuardUser? user, int? megabytes) => GuardLimit(
    host: _part(user?.host),
    account: _part(user?.account),
    megabytes: megabytes,
  );

  @override
  List<Object?> get props => [host, account, megabytes];
}

class StoredFile extends Equatable {
  const StoredFile({
    required this.id,
    required this.name,
    required this.user,
    this.size = 0,
    this.at,
    this.copies = 1,
    this.users = const [],
  });

  final String id;
  final String name;
  final GuardUser user;
  final int size;
  final DateTime? at;
  final int copies;
  final List<GuardUser> users;

  @override
  List<Object?> get props => [id, name, user, size, at, copies, users];
}

class GuardStorage extends Equatable {
  const GuardStorage({this.total = 0, this.files = const []});

  final int total;
  final List<StoredFile> files;

  @override
  List<Object?> get props => [total, files];
}
