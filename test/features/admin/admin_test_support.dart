import 'dart:convert';
import 'dart:typed_data';

import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/admin/domain/admin_logic.dart';
import 'package:kosta_legal/features/admin/domain/admin_models.dart';
import 'package:kosta_legal/features/admin/domain/admin_repository.dart';
import 'package:kosta_legal/features/attendance/domain/entities/attendance_row.dart';
import 'package:kosta_legal/features/attendance/domain/entities/attendance_status.dart';
import 'package:kosta_legal/features/attendance/domain/entities/daily_attendance_report.dart';
import 'package:kosta_legal/features/attendance/domain/entities/workday_settings.dart';
import 'package:kosta_legal/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';

final testNow = DateTime(2026, 12, 17, 10, 30);

const mainAdminAccess = AdminAccess(
  User(
    id: 1,
    email: 'chief@example.test',
    displayName: 'Главная Анна',
    role: 'Главный администратор',
  ),
);
const partnerAccess = AdminAccess(
  User(
    id: 3,
    email: 'partner@example.test',
    displayName: 'Партнёр Пётр',
    role: 'Партнер',
  ),
);
const managerAccess = AdminAccess(
  User(
    id: 30,
    email: 'manager@example.test',
    displayName: 'Менеджер',
    role: 'Сотрудник',
    timeTrackingRole: 'manager',
  ),
);
const guestAccess = AdminAccess(null);

const chief = AdminUser(
  id: 1,
  name: 'Анна Главная',
  email: 'chief@example.test',
  role: 'Главный администратор',
  position: 'Partner',
  ttRole: TimeTrackingRole.manager,
);
final lawyer = AdminUser(
  id: 2,
  name: 'Мария Соколова',
  email: 'msokolova@example.test',
  role: 'Сотрудник',
  position: 'Senior Associate',
  ttRole: TimeTrackingRole.user,
  initials: 'MSK',
  weeklyCapacity: 40,
  createdAt: DateTime(2024, 3, 12),
  updatedAt: DateTime(2026, 11, 2),
);
const partner = AdminUser(
  id: 3,
  name: 'Пётр Партнёр',
  email: 'partner@example.test',
  role: 'Партнер',
  position: 'Partner',
  ttRole: TimeTrackingRole.manager,
);
const newcomer = AdminUser(
  id: 4,
  name: 'Олег Новиков',
  email: 'onovikov@example.test',
  role: 'IT отдел',
);
const blockedUser = AdminUser(
  id: 5,
  name: 'Сергей Блинов',
  email: 'sblinov@example.test',
  role: 'Сотрудник',
  position: 'Trainee',
  blocked: true,
);
const archivedUser = AdminUser(
  id: 6,
  name: 'Архип Старый',
  email: 'old@example.test',
  role: 'Сотрудник',
  archived: true,
);
const manualUser = AdminUser(
  id: 2000000007,
  name: 'Вера Внештатная',
  position: 'Associate',
  ttRole: TimeTrackingRole.user,
  manual: true,
);

const testProjects = [
  AdminProject(
    id: 'a1',
    name: 'Сделка M&A',
    client: 'Альфа Групп',
    teamIds: {3},
  ),
  AdminProject(
    id: 'a2',
    name: 'Трудовые споры',
    client: 'Альфа Групп',
    teamIds: {3},
  ),
  AdminProject(id: 'b1', name: 'Лицензирование', client: 'Бета Банк'),
  AdminProject(
    id: 'z1',
    name: 'Старый аудит',
    client: 'Бета Банк',
    active: false,
    teamIds: {3},
  ),
];

const openRate = UserRate(
  id: 'r1',
  kind: RateKind.billable,
  amount: 120,
  currency: 'USD',
  from: '2026-01-01',
);
const projectRate = UserRate(
  id: 'r2',
  kind: RateKind.billable,
  amount: 150.5,
  currency: 'USD',
  from: '2025-01-01',
  to: '2025-12-31',
  projectId: 'a1',
);
const costRate = UserRate(
  id: 'c1',
  kind: RateKind.cost,
  amount: 1250000,
  currency: 'UZS',
);

final testPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class FakeAdminRepository implements AdminRepository {
  List<AdminUser> all = [
    chief,
    lawyer,
    partner,
    newcomer,
    blockedUser,
    archivedUser,
  ];
  List<String> positionList = ['Counsel', 'partner'];
  Map<String, int>? roleCounts;
  List<UserRate> billable = [openRate, projectRate];
  List<UserRate>? cost = [costRate];
  List<AdminProject> projectList = testProjects;
  List<AdminPartner> partnerList = const [
    AdminPartner(id: 3, name: 'Пётр Партнёр'),
    AdminPartner(id: 8, name: 'Без Проектов'),
  ];
  List<String> access = ['a1', 'z1'];
  bool transfer = false;
  Map<String, double> hours = {'a1': 12.5, 'z1': 1.25};
  List<TimeEntry> entries = const [
    TimeEntry(
      id: 'e1',
      authUserId: 2,
      workDate: '2026-12-10',
      durationSeconds: 5400,
      isBillable: true,
      projectId: 'a1',
      description: 'Проверка договора',
    ),
  ];
  String? changedRateId = 'r9';
  final calls = <String>[];
  final failures = <String, Object>{};

  Future<T> _run<T>(String call, T Function() body) async {
    calls.add(call);
    for (final MapEntry(:key, :value) in failures.entries) {
      if (call.startsWith(key)) throw value;
    }
    return body();
  }

  void _replace(int id, AdminUser Function(AdminUser user) change) =>
      all = [for (final user in all) user.id == id ? change(user) : user];

  AdminUser _with(
    AdminUser user, {
    String? role,
    TimeTrackingRole? ttRole,
    String? Function()? position,
  }) => AdminUser(
    id: user.id,
    name: user.name,
    email: user.email,
    role: role ?? user.role,
    position: position == null ? user.position : position(),
    ttRole: ttRole ?? user.ttRole,
    blocked: user.blocked,
    archived: user.archived,
  );

  @override
  Future<AdminUsersPage> users(
    AdminUsersFilter filter, {
    required int skip,
    required int limit,
  }) => _run('users q=${filter.query} role=${filter.role} '
      'archived=${filter.includeArchived} $skip/$limit', () {
    final found = [
      for (final user in all)
        if ((filter.includeArchived || !user.archived) &&
            (filter.role == null || user.role == filter.role) &&
            user.title.toLowerCase().contains(filter.query.toLowerCase()))
          user,
    ];
    final roles = <String, int>{};
    for (final user in all) {
      roles[user.role] = (roles[user.role] ?? 0) + 1;
    }
    return AdminUsersPage(
      items: found.skip(skip).take(limit).toList(),
      total: found.length,
      summary: AdminUsersSummary(
        total: all.length,
        active: all.where((user) => user.active).length,
        blocked: all.where((user) => user.blocked).length,
        archived: all.where((user) => user.archived).length,
        roles: roleCounts ?? roles,
      ),
    );
  });

  @override
  Future<List<String>> positions() => _run('positions', () => positionList);

  @override
  Future<void> setRole(int userId, String role) => _run(
    'role $userId $role',
    () => _replace(userId, (user) => _with(user, role: role)),
  );

  @override
  Future<void> setTimeTrackingRole(int userId, TimeTrackingRole role) => _run(
    'tt $userId ${role.name}',
    () => _replace(userId, (user) => _with(user, ttRole: role)),
  );

  @override
  Future<void> setPosition(int userId, String? position) => _run(
    'position $userId $position',
    () => _replace(userId, (user) => _with(user, position: () => position)),
  );

  @override
  Future<void> setBlocked(int userId, bool blocked) => _run(
    'block $userId $blocked',
    () => _replace(userId, (user) => user.copyWith(blocked: blocked)),
  );

  @override
  Future<void> setArchived(int userId, bool archived) => _run(
    'archive $userId $archived',
    () => _replace(userId, (user) => user.copyWith(archived: archived)),
  );

  @override
  Future<AdminUser> user(int userId) => _run(
    'user $userId',
    () => [...all, manualUser].firstWhere(
      (user) => user.id == userId,
      orElse: () => throw const ServerException('Сотрудник не найден'),
    ),
  );

  @override
  Future<AdminUser> setInitials(int userId, String initials) => _run(
    'initials $userId $initials',
    () => all
        .firstWhere((user) => user.id == userId)
        .copyWith(initials: initials),
  );

  @override
  Future<void> setManualArchived(AdminUser user, bool archived) =>
      _run('manual ${user.id} $archived', () {});

  @override
  Future<void> syncUser(AdminUser user, {double? weeklyCapacity}) =>
      _run('sync ${user.id} $weeklyCapacity', () {});

  @override
  Future<List<UserRate>> billableRates(int userId) =>
      _run('billable $userId', () => billable);

  @override
  Future<List<UserRate>?> costRates(int userId) =>
      _run('cost $userId', () => cost);

  String _draft(RateDraft draft) =>
      '${draft.kind.name} ${formatNumber(draft.amount)} ${draft.currency} '
      '${draft.from}..${draft.to} ${draft.projectId}';

  @override
  Future<void> createRate(int userId, RateDraft draft) =>
      _run('create ${_draft(draft)}', () {});

  @override
  Future<void> updateRate(int userId, String rateId, RateDraft draft) =>
      _run('update $rateId ${_draft(draft)}', () {});

  @override
  Future<void> setRateEnd(int userId, String rateId, String? to) =>
      _run('end $rateId $to', () {});

  @override
  Future<String?> changeRateFrom(
    int userId,
    RateDraft draft, {
    required String? sourceRateId,
  }) => _run('change $sourceRateId ${_draft(draft)}', () => changedRateId);

  @override
  Future<void> deleteRate(int userId, String rateId) =>
      _run('delete $rateId', () {});

  @override
  Future<List<AdminProject>> projects() => _run('projects', () => projectList);

  @override
  Future<List<AdminPartner>> partners() => _run('partners', () => partnerList);

  @override
  Future<List<String>> projectAccess(int userId) =>
      _run('access $userId', () => access);

  @override
  Future<void> setProjectAccess(int userId, List<String> projectIds) =>
      _run('grant ${projectIds.join(',')}', () => access = projectIds);

  @override
  Future<bool> canTransferWithoutAccess(int userId) =>
      _run('transfer? $userId', () => transfer);

  @override
  Future<void> setTransferWithoutAccess(int userId, bool enabled) =>
      _run('transfer $enabled', () => transfer = enabled);

  @override
  Future<Map<String, double>> projectHours(
    int userId,
    String from,
    String to,
  ) => _run('hours $from..$to', () => hours);

  @override
  Future<List<TimeEntry>> projectEntries(
    int userId,
    String projectId,
    String from,
    String to,
  ) => _run('entries $projectId $from..$to', () => entries);

  @override
  Future<Uint8List> photo(String url) => _run('photo $url', () => testPng);
}

AttendanceRecord punch(
  String id,
  String name,
  int hour,
  int minute, {
  String department = '',
}) => AttendanceRecord(
  cameraIp: '10.0.0.1',
  personId: id,
  name: name,
  department: department,
  time: DateTime(2026, 12, 17, hour, minute),
  checkpoint: 'Вход',
);

class FakeAttendanceRepository implements AttendanceRepository {
  List<AttendanceRecord> records = [
    punch('11', 'Мария Соколова', 9, 5, department: 'Юристы'),
    punch('12', 'Олег Новиков', 10, 27, department: 'IT'),
    punch('12', 'Олег Новиков', 13, 2, department: 'IT'),
    punch('13', 'Вера Громова', 9, 41, department: 'Бухгалтерия'),
  ];
  List<AttendanceRow> daily = const [
    AttendanceRow(
      key: '1',
      date: '2026-12-17',
      name: 'Вера Громова',
      status: AttendanceStatus.late,
      cameraEmployeeNo: '13',
      explanationText: 'Застряла в пробке на мосту',
      explanationFileUrl: '/api/v1/media/explanations/1.jpg',
    ),
  ];
  Object? recordsFailure;
  Object? dailyFailure;
  Object? workdayFailure;
  String? requestedDay;

  @override
  Future<AttendanceReport> fetchDailyReport(String day) async {
    if (dailyFailure != null) throw dailyFailure!;
    return AttendanceReport(dateFrom: day, dateTo: day, rows: daily);
  }

  @override
  Future<List<AttendanceRecord>> fetchRangeRecords({
    required String dateFrom,
    String? dateTo,
  }) async {
    requestedDay = dateFrom;
    if (recordsFailure != null) throw recordsFailure!;
    return records;
  }

  @override
  Future<WorkdaySettings> fetchWorkdaySettings() async {
    if (workdayFailure != null) throw workdayFailure!;
    return const WorkdaySettings(lateMinutes: 10);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
