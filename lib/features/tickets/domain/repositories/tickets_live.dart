import '../entities/ticket_live_event.dart';

abstract interface class TicketsLive {
  Stream<TicketLiveEvent> get events;
}
