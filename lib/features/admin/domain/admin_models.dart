import 'package:equatable/equatable.dart';

const manualUserIdFloor = 2000000000;
const defaultWeeklyCapacity = 35.0;

enum TimeTrackingRole {
  none(null, 'Не назначена'),
  user('user', 'Сотрудник'),
  manager('manager', 'Менеджер');

  const TimeTrackingRole(this.apiValue, this.label);

  final String? apiValue;
  final String label;
}

class AdminUser extends Equatable {
  const AdminUser({
    required this.id,
    this.email = '',
    this.name = '',
    this.picture,
    this.role = '',
    this.position,
    this.blocked = false,
    this.archived = false,
    this.ttRole = TimeTrackingRole.none,
    this.createdAt,
    this.updatedAt,
    this.initials = '',
    this.weeklyCapacity,
    this.manual = false,
    this.canTransferWithoutAccess = false,
  });

  final int id;
  final String email;
  final String name;
  final String? picture;
  final String role;
  final String? position;
  final bool blocked;
  final bool archived;
  final TimeTrackingRole ttRole;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String initials;
  final double? weeklyCapacity;
  final bool manual;
  final bool canTransferWithoutAccess;

  String get title => name.isNotEmpty
      ? name
      : email.isNotEmpty
      ? email
      : 'ID $id';

  bool get active => !blocked && !archived;

  AdminUser copyWith({
    bool? blocked,
    bool? archived,
    String? initials,
    double? weeklyCapacity,
    bool? canTransferWithoutAccess,
  }) => AdminUser(
    id: id,
    email: email,
    name: name,
    picture: picture,
    role: role,
    position: position,
    blocked: blocked ?? this.blocked,
    archived: archived ?? this.archived,
    ttRole: ttRole,
    createdAt: createdAt,
    updatedAt: updatedAt,
    initials: initials ?? this.initials,
    weeklyCapacity: weeklyCapacity ?? this.weeklyCapacity,
    manual: manual,
    canTransferWithoutAccess:
        canTransferWithoutAccess ?? this.canTransferWithoutAccess,
  );

  @override
  List<Object?> get props => [
    id,
    email,
    name,
    picture,
    role,
    position,
    blocked,
    archived,
    ttRole,
    createdAt,
    updatedAt,
    initials,
    weeklyCapacity,
    manual,
    canTransferWithoutAccess,
  ];
}

class AdminUsersSummary extends Equatable {
  const AdminUsersSummary({
    this.total = 0,
    this.active = 0,
    this.blocked = 0,
    this.archived = 0,
    this.roles = const {},
  });

  final int total;
  final int active;
  final int blocked;
  final int archived;
  final Map<String, int> roles;

  @override
  List<Object?> get props => [total, active, blocked, archived, roles];
}

class AdminUsersPage extends Equatable {
  const AdminUsersPage({
    this.items = const [],
    this.total = 0,
    this.summary = const AdminUsersSummary(),
  });

  final List<AdminUser> items;
  final int total;
  final AdminUsersSummary summary;

  @override
  List<Object?> get props => [items, total, summary];
}

class AdminUsersFilter extends Equatable {
  const AdminUsersFilter({
    this.query = '',
    this.role,
    this.includeArchived = false,
  });

  final String query;
  final String? role;
  final bool includeArchived;

  int get activeCount => (role == null ? 0 : 1) + (includeArchived ? 1 : 0);

  @override
  List<Object?> get props => [query, role, includeArchived];
}

enum RateKind {
  billable('Оплачиваемые'),
  cost('Себестоимость');

  const RateKind(this.label);

  final String label;
}

class UserRate extends Equatable {
  const UserRate({
    required this.id,
    required this.kind,
    required this.amount,
    required this.currency,
    this.from,
    this.to,
    this.projectId,
  });

  final String id;
  final RateKind kind;
  final double amount;
  final String currency;
  final String? from;
  final String? to;
  final String? projectId;

  @override
  List<Object?> get props => [id, kind, amount, currency, from, to, projectId];
}

class RateDraft extends Equatable {
  const RateDraft({
    required this.kind,
    required this.amount,
    required this.currency,
    this.from,
    this.to,
    this.projectId,
  });

  final RateKind kind;
  final double amount;
  final String currency;
  final String? from;
  final String? to;
  final String? projectId;

  @override
  List<Object?> get props => [kind, amount, currency, from, to, projectId];
}

class AdminProject extends Equatable {
  const AdminProject({
    required this.id,
    required this.name,
    this.client = '',
    this.active = true,
    this.teamIds = const {},
  });

  final String id;
  final String name;
  final String client;
  final bool active;
  final Set<int> teamIds;

  String get label => client.isEmpty ? name : '$client · $name';

  @override
  List<Object?> get props => [id, name, client, active, teamIds];
}

class AdminPartner extends Equatable {
  const AdminPartner({required this.id, required this.name});

  final int id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}

enum ProjectStatus {
  active('Активные'),
  archived('Архивные'),
  all('Все');

  const ProjectStatus(this.label);

  final String label;
}

enum PeriodSpan {
  week('Неделя'),
  month('Месяц'),
  quarter('Квартал'),
  year('Год'),
  all('За всё время');

  const PeriodSpan(this.label);

  final String label;
}

class LateEmployee extends Equatable {
  const LateEmployee({
    required this.name,
    required this.department,
    required this.arrival,
    required this.minutesLate,
    this.explanation,
    this.explanationPhoto,
  });

  final String name;
  final String department;
  final DateTime arrival;
  final int minutesLate;
  final String? explanation;
  final String? explanationPhoto;

  @override
  List<Object?> get props => [
    name,
    department,
    arrival,
    minutesLate,
    explanation,
    explanationPhoto,
  ];
}

class LateReport extends Equatable {
  const LateReport({this.total = 0, this.late = const []});

  final int total;
  final List<LateEmployee> late;

  int get onTime => total - late.length;

  @override
  List<Object?> get props => [total, late];
}
