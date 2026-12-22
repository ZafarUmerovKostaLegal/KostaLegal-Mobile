class TtReportEntry {
  const TtReportEntry({
    required this.key,
    required this.employeeName,
    this.id = '',
    this.authUserId = 0,
    this.workDate = '',
    this.recordedAt = '',
    this.hours = 0,
    this.billableHours = 0,
    this.amount = 0,
    this.rate = 0,
    this.currency = '',
    this.isBillable = false,
    this.isInvoiced = false,
    this.isPaid = false,
    this.isVoided = false,
    this.isReallocated = false,
    this.isAggregate = false,
    this.projectId = '',
    this.projectName = '',
    this.clientId = '',
    this.clientName = '',
    this.taskId = '',
    this.taskName = '',
    this.note = '',
    this.scopeColor = '',
    this.position = '',
  });

  final String key;
  final String id;
  final int authUserId;
  final String employeeName;
  final String position;
  final String workDate;
  final String recordedAt;
  final double hours;
  final double billableHours;
  final double amount;
  final double rate;
  final String currency;
  final bool isBillable;
  final bool isInvoiced;
  final bool isPaid;
  final bool isVoided;
  final bool isReallocated;
  final bool isAggregate;
  final String projectId;
  final String projectName;
  final String clientId;
  final String clientName;
  final String taskId;
  final String taskName;
  final String note;
  final String scopeColor;

  int get durationSeconds =>
      ((isBillable && billableHours > 0 ? billableHours : hours) * 3600)
          .round();

  String get searchHaystack => [
    employeeName,
    workDate,
    projectName,
    clientName,
    taskName,
    note,
  ].join(' ').toLowerCase();
}
