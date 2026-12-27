enum TtReviewEventKind {
  submitted,
  resubmitted,
  priority,
  signed,
  unsigned,
  confirmed,
  reopened,
  reset,
}

class TtReviewEvent {
  const TtReviewEvent({
    required this.id,
    required this.kind,
    required this.at,
    this.from = '',
    this.to = '',
    this.actorId = 0,
    this.legacy = false,
  });

  final String id;
  final TtReviewEventKind kind;
  final DateTime at;
  final String from;
  final String to;
  final int actorId;
  final bool legacy;
}
