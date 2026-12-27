import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/admin/domain/admin_models.dart';
import 'package:kosta_legal/features/contacts/domain/contacts_models.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_catalog.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_duplicates.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_projects.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_projects_repository.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_settings_repository.dart';
import 'package:kosta_legal/features/time_tracking/presentation/projects_env.dart';

import '../admin/admin_test_support.dart';
import '../contacts/contacts_test_support.dart';

final projectsNow = DateTime(2026, 12, 17, 10, 30);

const alpha = ClientInfo(
  id: 'alpha',
  createdAt: '2024-01-01',
  details: ClientDraft(
    name: 'Альфа Групп',
    address: 'Ташкент, Навои 1',
    phone: '+998 90 111-22-33',
    email: 'office@alpha.test',
    tax: 12,
    contactName: 'Ольга Ким',
  ),
);
const beta = ClientInfo(
  id: 'beta',
  createdAt: '2024-02-01',
  details: ClientDraft(name: 'Бета Банк', currency: 'UZS', dueDays: 0),
);
const oldClient = ClientInfo(
  id: 'old',
  archived: true,
  createdAt: '2023-02-01',
  details: ClientDraft(name: 'Старый клиент', dueDays: null),
);

const deal = ProjectInfo(
  id: 'deal',
  clientId: 'alpha',
  name: 'Сделка с активами',
  code: 'KL-SDSA-02/01',
  budgetAmount: 5000,
  start: '2026-10-01',
  notes: 'Отчёт по пятницам',
  partnerIds: {3},
  memberIds: {2, 3},
);
const court = ProjectInfo(
  id: 'court',
  clientId: 'alpha',
  name: 'Судебный спор',
  pausedFlag: true,
  budgetHours: 40,
  budgetType: 'total_project_hours',
  memberIds: {2},
  deletable: true,
);
const audit = ProjectInfo(
  id: 'audit',
  clientId: 'beta',
  name: 'Аудит договоров',
  currency: 'UZS',
  type: ProjectType.hourPackage,
  packageHours: 10,
  packageFee: 1500000,
  projectRateMode: true,
  projectRate: 200000,
);
const closed = ProjectInfo(
  id: 'closed',
  clientId: 'beta',
  name: 'Закрытый проект',
  end: '2026-12-16',
);

final sampleDashboard = ProjectDashboard(
  currency: 'USD',
  hours: 12.5,
  billableHours: 10,
  nonBillableHours: 2.5,
  amount: 1500,
  cost: 400,
  costComplete: false,
  unbilled: 700,
  expenses: 50,
  expensesUzs: 620000,
  expenseCount: 2,
  budget: const [
    BudgetSlice(limit: 5000, spent: 5600, currency: 'USD'),
    BudgetSlice(limit: 40, spent: 10),
  ],
  weeks: [
    ProjectWeek(start: DateTime(2026, 11, 30), billable: 4, nonBillable: 0),
    ProjectWeek(start: DateTime(2026, 12, 7), billable: 6, nonBillable: 2.5),
  ],
  tasks: const [
    ProjectTaskUse(
      id: 't1',
      name: 'Drafting',
      billable: true,
      hours: 10,
      amount: 1500,
      workers: [ProjectWorker(name: 'Мария Соколова', hours: 10)],
    ),
    ProjectTaskUse(
      id: 't2',
      name: 'Accounting',
      billable: false,
      hours: 2.5,
      amount: 0,
    ),
  ],
  team: const [
    ProjectWorker(
      name: 'Мария Соколова',
      hours: 12.5,
      billableHours: 10,
      amount: 1500,
    ),
  ],
  invoices: const [
    ProjectInvoice(
      id: 'inv1',
      amount: 800,
      currency: 'USD',
      issued: '2026-12-05',
      status: 'paid',
    ),
  ],
);

class FakeProjects implements TtProjectsRepository {
  List<ClientInfo> clientList = [alpha, beta, oldClient];
  List<ProjectInfo> projectList = [deal, court, audit, closed];
  List<ClientContact> contactList = const [
    ClientContact(id: 'c1', name: 'Иван Ли', phone: '+998 1'),
  ];
  List<ProjectMember> memberList = const [
    ProjectMember(id: 2, name: 'Мария Соколова', position: 'Associate'),
    ProjectMember(id: 3, name: 'Пётр Партнёр', position: 'Partner'),
  ];
  Map<String, ProjectBudgetUse> use = const {
    'deal': ProjectBudgetUse(
      limit: 5000,
      spent: 3750,
      percent: 75,
      hours: 25,
      configured: true,
    ),
    'audit': ProjectBudgetUse(hours: 3.5),
  };
  ProjectDashboard? board = sampleDashboard;
  bool? flat = true;
  final calls = <String>[];
  final failures = <String, String>{};
  ClientDraft? savedClient;
  ClientContact? savedContact;
  ProjectForm? savedForm;
  List<NewProjectMember> savedMembers = const [];
  List<String> savedTasks = const [];

  Future<T> _run<T>(String call, T Function() body) async {
    calls.add(call);
    for (final MapEntry(:key, :value) in failures.entries) {
      if (call.startsWith(key)) throw ServerException(value);
    }
    return body();
  }

  @override
  Future<List<ClientInfo>> clients() => _run('clients', () => clientList);

  @override
  Future<ClientInfo> createClient(ClientDraft draft) =>
      _run('createClient', () {
        savedClient = draft;
        final client = ClientInfo(
          id: 'new',
          details: draft,
          createdAt: '2026-12-17',
        );
        clientList = [...clientList, client];
        return client;
      });

  @override
  Future<ClientInfo> updateClient(String id, ClientDraft draft) =>
      _run('updateClient $id', () {
        savedClient = draft;
        return ClientInfo(id: id, details: draft);
      });

  @override
  Future<void> setClientArchived(String id, bool archived) => _run(
    'archiveClient $id $archived',
    () => clientList = [
      for (final client in clientList)
        client.id == id
            ? ClientInfo(id: id, details: client.details, archived: archived)
            : client,
    ],
  );

  @override
  Future<void> deleteClient(String id) => _run(
    'deleteClient $id',
    () => clientList = [
      for (final client in clientList)
        if (client.id != id) client,
    ],
  );

  @override
  Future<List<ClientContact>> contacts(String clientId) =>
      _run('contacts $clientId', () => contactList);

  @override
  Future<void> saveContact(String clientId, ClientContact contact) =>
      _run('saveContact $clientId ${contact.id}', () => savedContact = contact);

  @override
  Future<void> deleteContact(String clientId, String contactId) =>
      _run('deleteContact $clientId $contactId', () => contactList = const []);

  @override
  Future<List<ProjectInfo>> projects() => _run('projects', () => projectList);

  @override
  Future<ProjectInfo> project(String clientId, String projectId) => _run(
    'project $clientId $projectId',
    () => projectList.firstWhere((project) => project.id == projectId),
  );

  @override
  Stream<Map<String, ProjectBudgetUse>> budgets(
    List<String> projectIds,
  ) async* {
    yield await _run('budgets ${projectIds.join(',')}', () => use);
  }

  @override
  Future<ProjectInfo> createProject(
    String clientId,
    ProjectForm form, {
    required List<NewProjectMember> members,
    required List<String> tasks,
  }) => _run('createProject $clientId', () {
    savedForm = form;
    savedMembers = members;
    savedTasks = tasks;
    final project = ProjectInfo(
      id: 'created',
      clientId: clientId,
      name: form.name,
    );
    projectList = [...projectList, project];
    return project;
  });

  @override
  Future<ProjectInfo> updateProject(ProjectInfo project, ProjectForm form) =>
      _run('updateProject ${project.id}', () {
        savedForm = form;
        return project;
      });

  ProjectInfo _with(ProjectInfo project, {bool? archived, bool? paused}) =>
      ProjectInfo(
        id: project.id,
        clientId: project.clientId,
        name: project.name,
        deletable: project.deletable,
        archivedFlag: archived ?? project.archivedFlag,
        pausedFlag: paused ?? project.pausedFlag,
      );

  void _replace(ProjectInfo next) => projectList = [
    for (final project in projectList) project.id == next.id ? next : project,
  ];

  @override
  Future<void> setProjectArchived(ProjectInfo project, bool archived) => _run(
    'archive ${project.id} $archived',
    () => _replace(_with(project, archived: archived, paused: false)),
  );

  @override
  Future<void> setProjectPaused(ProjectInfo project, bool paused) => _run(
    'pause ${project.id} $paused',
    () => _replace(_with(project, paused: paused)),
  );

  @override
  Future<void> deleteProject(ProjectInfo project) =>
      _run('deleteProject ${project.id}', () {});

  @override
  Future<ProjectInfo> duplicateProject(
    ProjectInfo project,
    List<int> memberIds,
  ) => _run('duplicate ${project.id} $memberIds', () {
    final copy = ProjectInfo(
      id: 'copy',
      clientId: project.clientId,
      name: '${project.name} (копия)',
    );
    projectList = [...projectList, copy];
    return copy;
  });

  @override
  Future<List<ProjectMember>> members(String projectId) =>
      _run('members $projectId', () => memberList);

  @override
  Future<void> addMember(String projectId, int userId, {double? rate}) =>
      _run('add $projectId $userId $rate', () {});

  @override
  Future<void> removeMember(String projectId, int userId) =>
      _run('remove $projectId $userId', () {});

  @override
  Future<bool?> flatRegistration(ProjectInfo project) =>
      _run('flat? ${project.id}', () => flat);

  @override
  Future<void> setFlatRegistration(ProjectInfo project, bool flat) =>
      _run('flat ${project.id} $flat', () {});

  @override
  Future<ProjectDashboard?> dashboard(
    ProjectInfo project, {
    required String from,
    required String to,
  }) => _run('dashboard ${project.id} $from $to', () => board);

  List<DuplicateGroup> duplicateGroups = const [];
  List<ArchivedEntry> archiveList = const [];
  List<String> skippedReasons = const [];
  List<(String, String)> archivedPairs = const [];

  @override
  Future<List<DuplicateGroup>> duplicates(
    ProjectRef project, {
    required String from,
    required String to,
  }) => _run(
    'duplicates ${project.clientId} ${project.projectId} $from $to',
    () => duplicateGroups,
  );

  @override
  Future<ArchiveResult> archiveDuplicates(
    ProjectRef project,
    List<(DuplicateGroup, DuplicateEntry)> entries,
  ) => _run('archiveDuplicates ${project.projectId}', () {
    archivedPairs = [
      for (final (group, entry) in entries) (group.id, entry.id),
    ];
    duplicateGroups = const [];
    return ArchiveResult(
      archived: entries.length - skippedReasons.length,
      skipped: skippedReasons,
    );
  });

  @override
  Future<List<ArchivedEntry>> archivedEntries(ProjectRef project) =>
      _run('archived ${project.projectId}', () => archiveList);

  @override
  Future<void> restoreEntry(ProjectRef project, String archiveId) => _run(
    'restore ${project.projectId} $archiveId',
    () => archiveList = const [],
  );
}

class FakeOrgUsers extends Fake implements TtSettingsRepository {
  Set<int> ids = {2, 3};

  @override
  Future<List<TtOrgUser>> listOrgUsers() async => [
    for (final id in ids) TtOrgUser(authUserId: id, email: '$id@example.test'),
  ];
}

class ProjectsFakes {
  final repository = FakeProjects();
  final admin = FakeAdminRepository()
    ..billable = const [
      UserRate(
        id: 'common',
        kind: RateKind.billable,
        amount: 120,
        currency: 'USD',
      ),
    ];
  final contacts = FakeContactsRepository()
    ..colleagueList = const [
      Colleague(id: 2, name: 'Мария Соколова', position: 'Associate'),
      Colleague(id: 3, name: 'Пётр Партнёр', position: 'Partner'),
      Colleague(id: 4, name: 'Олег Новиков', email: 'oleg@example.test'),
      Colleague(id: 9, name: 'Служебный', email: 'admin@example.test'),
    ];
  final users = FakeOrgUsers();

  late final env = ProjectsEnv(
    repository: repository,
    admin: admin,
    contacts: contacts,
    settings: users,
    now: () => projectsNow,
  );
}
