import 'package:equatable/equatable.dart';

enum LeaveStatus { pending, pendingFinal, approved, declined, cancelled }

LeaveStatus leaveStatusFromApi(String? raw) => switch (raw) {
  'pending_final' => LeaveStatus.pendingFinal,
  'approved' => LeaveStatus.approved,
  'declined' => LeaveStatus.declined,
  'cancelled' || 'canceled' || 'withdrawn' => LeaveStatus.cancelled,
  _ => LeaveStatus.pending,
};

class LeaveKind extends Equatable {
  const LeaveKind({
    required this.code,
    required this.kind,
    required this.label,
    this.description,
  });

  final int code;

  final String kind;
  final String label;
  final String? description;

  @override
  List<Object?> get props => [code, kind, label, description];
}

class LeaveBalance extends Equatable {
  const LeaveBalance({
    required this.year,
    required this.entitledDays,
    required this.usedDays,
    required this.pendingDays,
    required this.remainingDays,
    required this.continuousSatisfied,
    this.minContinuousDays = 14,
    this.flexibleDaysMax = 7,
    this.flexibleDaysUsed = 0,
    this.flexibleDaysRemaining = 7,
  });

  final int year;
  final int entitledDays;
  final int usedDays;
  final int pendingDays;
  final int remainingDays;

  final bool continuousSatisfied;
  final int minContinuousDays;
  final int flexibleDaysMax;
  final int flexibleDaysUsed;
  final int flexibleDaysRemaining;

  @override
  List<Object?> get props => [
    year,
    entitledDays,
    usedDays,
    pendingDays,
    remainingDays,
    continuousSatisfied,
    minContinuousDays,
    flexibleDaysMax,
    flexibleDaysUsed,
    flexibleDaysRemaining,
  ];
}

class VacationPartner extends Equatable {
  const VacationPartner({
    required this.userId,
    required this.name,
    this.email,
    this.position,
  });

  final int userId;
  final String name;
  final String? email;
  final String? position;

  @override
  List<Object?> get props => [userId, name, email, position];
}

class LeaveRequest extends Equatable {
  const LeaveRequest({
    required this.id,
    required this.status,
    required this.kind,
    required this.kindCode,
    required this.employeeUserId,
    required this.employeeName,
    required this.dateFrom,
    required this.dateTo,
    required this.daysCount,
    this.employeeEmail,
    this.employeePosition,
    this.partnerUserId,
    this.partnerName,
    this.partnerEmail,
    this.reason,
    this.decisionAt,
    this.decisionReason,
    this.finalDecisionAt,
    this.finalDecisionReason,
    this.managingPartnerName,
    this.managingPartnerEmail,
    this.filedByUserId,
    this.filedByName,
    this.createdAt,
  });

  final int id;
  final LeaveStatus status;
  final String kind;
  final int kindCode;
  final int? employeeUserId;
  final String employeeName;
  final String? employeeEmail;
  final String? employeePosition;
  final int? partnerUserId;
  final String? partnerName;
  final String? partnerEmail;

  final String dateFrom;
  final String dateTo;
  final int daysCount;
  final String? reason;
  final DateTime? decisionAt;
  final String? decisionReason;
  final DateTime? finalDecisionAt;
  final String? finalDecisionReason;
  final String? managingPartnerName;
  final String? managingPartnerEmail;
  final int? filedByUserId;
  final String? filedByName;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [
    id,
    status,
    kind,
    kindCode,
    employeeUserId,
    employeeName,
    employeeEmail,
    employeePosition,
    partnerUserId,
    partnerName,
    partnerEmail,
    dateFrom,
    dateTo,
    daysCount,
    reason,
    decisionAt,
    decisionReason,
    finalDecisionAt,
    finalDecisionReason,
    managingPartnerName,
    managingPartnerEmail,
    filedByUserId,
    filedByName,
    createdAt,
  ];
}

class AbsenceDay extends Equatable {
  const AbsenceDay({
    required this.employeeId,
    required this.name,
    required this.date,
    required this.kind,
    required this.kindCode,
  });

  final int employeeId;
  final String name;

  final String date;
  final String kind;
  final int kindCode;

  @override
  List<Object?> get props => [employeeId, name, date, kind, kindCode];
}

class LeaveBadge extends Equatable {
  const LeaveBadge({this.toDecide = 0, this.minePending = 0});

  final int toDecide;
  final int minePending;

  @override
  List<Object?> get props => [toDecide, minePending];
}

class LeaveRequestDraft extends Equatable {
  const LeaveRequestDraft({
    required this.kind,
    required this.dateFrom,
    required this.dateTo,
    required this.partnerUserId,
    this.reason,
    this.employeeUserId,
    this.employeeName,
  });

  final String kind;
  final String dateFrom;
  final String dateTo;
  final int partnerUserId;
  final String? reason;
  final int? employeeUserId;
  final String? employeeName;

  @override
  List<Object?> get props => [
    kind,
    dateFrom,
    dateTo,
    partnerUserId,
    reason,
    employeeUserId,
    employeeName,
  ];
}

class VacationViewer extends Equatable {
  const VacationViewer({
    required this.id,
    required this.email,
    required this.name,
    this.role,
    this.position,
    this.permissions = const {},
  });

  final int id;
  final String email;
  final String name;
  final String? role;
  final String? position;
  final Map<String, dynamic> permissions;

  @override
  List<Object?> get props => [id, email, name, role, position, permissions];
}
