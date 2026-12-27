class DuplicateEntry {
  const DuplicateEntry({
    required this.id,
    required this.userId,
    required this.workDate,
    this.userName = '',
    this.taskName = '',
    this.note = '',
    this.hours = 0,
    this.amount = 0,
    this.currency = '',
    this.createdAt = '',
  });

  final String id;
  final int userId;
  final String workDate;
  final String userName;
  final String taskName;
  final String note;
  final double hours;
  final double amount;
  final String currency;
  final String createdAt;

  String get key => '$userId:$id';
}

class DuplicateGroup {
  const DuplicateGroup({
    required this.id,
    required this.workDate,
    required this.entries,
    this.userId = 0,
    this.userName = '',
    this.taskName = '',
  });

  final String id;
  final String workDate;
  final int userId;
  final String userName;
  final String taskName;
  final List<DuplicateEntry> entries;
}

class ArchivedEntry {
  const ArchivedEntry({
    required this.id,
    this.workDate = '',
    this.userName = '',
    this.taskName = '',
    this.note = '',
    this.hours = 0,
    this.archivedAt = '',
  });

  final String id;
  final String workDate;
  final String userName;
  final String taskName;
  final String note;
  final double hours;
  final String archivedAt;
}

class ArchiveResult {
  const ArchiveResult({this.archived = 0, this.skipped = const []});

  final int archived;
  final List<String> skipped;
}

class ProjectRef {
  const ProjectRef(this.clientId, this.projectId);

  final String clientId;
  final String projectId;
}
