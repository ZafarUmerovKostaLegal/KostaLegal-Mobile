import 'package:equatable/equatable.dart';

class Colleague extends Equatable {
  const Colleague({
    required this.id,
    this.name = '',
    this.email = '',
    this.role = '',
    this.position = '',
    this.picture,
  });

  final int id;
  final String name;
  final String email;
  final String role;
  final String position;
  final String? picture;

  @override
  List<Object?> get props => [id, name, email, role, position, picture];
}

class ClientPerson extends Equatable {
  const ClientPerson({
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
  });

  final String id;
  final String name;
  final String phone;
  final String email;

  @override
  List<Object?> get props => [id, name, phone, email];
}

class ContactClient extends Equatable {
  const ContactClient({
    required this.id,
    required this.name,
    this.address = '',
    this.phone = '',
    this.email = '',
    this.primary,
    this.extra = const [],
    this.archived = false,
  });

  final String id;
  final String name;
  final String address;
  final String phone;
  final String email;
  final ClientPerson? primary;
  final List<ClientPerson> extra;
  final bool archived;

  ContactClient withExtra(List<ClientPerson> extra) => ContactClient(
    id: id,
    name: name,
    address: address,
    phone: phone,
    email: email,
    primary: primary,
    extra: extra,
    archived: archived,
  );

  @override
  List<Object?> get props => [
    id,
    name,
    address,
    phone,
    email,
    primary,
    extra,
    archived,
  ];
}

class ClientPersonDraft extends Equatable {
  const ClientPersonDraft({
    required this.name,
    this.phone = '',
    this.email = '',
  });

  final String name;
  final String phone;
  final String email;

  @override
  List<Object?> get props => [name, phone, email];
}

class ContactCard extends Equatable {
  const ContactCard({
    required this.id,
    required this.name,
    this.subtitle = '',
    this.phone = '',
    this.email = '',
    this.picture,
    this.isClient = false,
    this.isPrimary = false,
  });

  final String id;
  final String name;
  final String subtitle;
  final String phone;
  final String email;
  final String? picture;
  final bool isClient;
  final bool isPrimary;

  @override
  List<Object?> get props => [
    id,
    name,
    subtitle,
    phone,
    email,
    picture,
    isClient,
    isPrimary,
  ];
}

class InternalExtension extends Equatable {
  const InternalExtension({
    required this.id,
    required this.fullName,
    required this.extension,
  });

  final int id;
  final String fullName;
  final String extension;

  @override
  List<Object?> get props => [id, fullName, extension];
}
