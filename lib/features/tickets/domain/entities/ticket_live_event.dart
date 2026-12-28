import 'package:equatable/equatable.dart';

class TicketLiveEvent extends Equatable {
  const TicketLiveEvent(this.uuid);

  const TicketLiveEvent.resync() : uuid = null;

  final String? uuid;

  bool touches(String ticket) => uuid == null || uuid == ticket;

  @override
  List<Object?> get props => [uuid];
}
