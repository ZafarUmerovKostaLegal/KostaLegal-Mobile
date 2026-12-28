import 'package:equatable/equatable.dart';

import '../../../../core/text/keyboard_layout.dart';

class TicketPartner extends Equatable {
  const TicketPartner({required this.id, required this.name, this.email = ''});

  final int id;
  final String name;
  final String email;

  bool matches(String query) =>
      matchesSearch('$name $email', searchVariants(query));

  @override
  List<Object?> get props => [id, name, email];
}
