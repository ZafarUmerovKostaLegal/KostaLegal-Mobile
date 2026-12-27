import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/admin/domain/admin_models.dart';
import 'package:kosta_legal/features/contacts/domain/contacts_models.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_projects.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_projects_logic.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_catalog_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_project_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_project_form_cubit.dart';

import 'tt_projects_test_support.dart';

const _oleg = Colleague(id: 4, name: 'Олег', email: 'oleg@example.test');

void main() {
  late ProjectsFakes fakes;
  FakeProjects repository() => fakes.repository;

  setUp(() => fakes = ProjectsFakes());

  group('catalog', () {
    test('loads budgets only for the shown projects', () async {
      final cubit = TtCatalogCubit(fakes.env, withBudgets: true);
      await cubit.load();
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.partners, isNotEmpty);
      expect(cubit.state.budgets.keys, contains('deal'));
      expect(repository().calls.last, 'budgets deal,audit');
      await cubit.show(null);
      expect(repository().calls.last, 'budgets court,closed');
      await cubit.show(ProjectState.active);
      expect(repository().calls.last, 'budgets court,closed');
      await cubit.close();
    });

    test('failures of partners and budgets do not hide projects', () async {
      fakes.admin.failures['partners'] = Exception();
      repository().failures['budgets'] = 'нет';
      final cubit = TtCatalogCubit(fakes.env, withBudgets: true);
      await cubit.load();
      expect(cubit.state.error, isNull);
      expect(cubit.state.projects, hasLength(4));
      repository().failures.clear();
      await cubit.show(ProjectState.active);
      expect(cubit.state.budgets, isNotEmpty);
      await cubit.close();
    });

    test('a failed load keeps the previous data', () async {
      final cubit = TtCatalogCubit(fakes.env);
      await cubit.load();
      repository().failures['projects'] = 'Сервис недоступен';
      await cubit.load();
      expect(cubit.state.error, 'Сервис недоступен');
      expect(cubit.state.clients, hasLength(3));
      await cubit.close();
    });

    test('client changes reload the list', () async {
      final cubit = TtCatalogCubit(fakes.env);
      await cubit.load();
      expect(await cubit.saveClient(const ClientDraft(name: 'Новый')), isNull);
      expect(cubit.state.clients.last.name, 'Новый');
      expect(await cubit.setClientArchived('beta', true), isNull);
      expect(cubit.state.client('beta')?.archived, isTrue);
      repository().failures['deleteClient'] = 'Нельзя';
      expect(await cubit.deleteClient('beta'), 'Нельзя');
      expect(cubit.state.client('beta'), isNotNull);
      await cubit.close();
    });
  });

  group('project', () {
    test('finds the client when the link has none', () async {
      final cubit = TtProjectCubit(fakes.env, projectId: 'deal');
      await cubit.load();
      expect(cubit.state.project, deal);
      expect(cubit.state.client, 'Альфа Групп');
      expect(repository().calls, contains('project alpha deal'));
      expect(repository().calls.last, 'dashboard deal 2026-12-01 2026-12-31');
      await cubit.close();
    });

    test('an unknown project shows an error', () async {
      final cubit = TtProjectCubit(fakes.env, projectId: 'none');
      await cubit.load();
      expect(cubit.state.error, contains('не найден'));
      await cubit.close();
    });

    test('a dashboard failure keeps the project', () async {
      repository().failures['dashboard'] = 'Нет сводки';
      final cubit = TtProjectCubit(
        fakes.env,
        projectId: 'deal',
        clientId: 'alpha',
      );
      await cubit.load();
      expect(cubit.state.project, deal);
      expect(cubit.state.dashboardError, 'Нет сводки');
      repository().failures.clear();
      await cubit.setPeriod(ProjectPeriod.of(PeriodSpan.year, projectsNow));
      expect(cubit.state.dashboard, isNotNull);
      expect(repository().calls.last, 'dashboard deal 2026-01-01 2026-12-31');
      await cubit.close();
    });

    test('pause, archive and copies', () async {
      final cubit = TtProjectCubit(
        fakes.env,
        projectId: 'deal',
        clientId: 'alpha',
      );
      await cubit.load();
      expect(await cubit.setPaused(true), isNull);
      expect(cubit.state.project?.pausedFlag, isTrue);
      repository().failures['archive'] = 'Нельзя';
      expect(await cubit.setArchived(true), 'Нельзя');
      expect(cubit.state.busy, isFalse);
      final (copy, error) = await cubit.duplicate();
      expect((copy?.id, error), ('copy', null));
      expect(repository().calls.last, 'duplicate deal []');
      await cubit.close();
    });

    test('a copy with one shared rate keeps the active team', () async {
      repository().memberList = const [
        ProjectMember(id: 2, name: 'А'),
        ProjectMember(id: 5, name: 'Б', active: false),
      ];
      final cubit = TtProjectCubit(
        fakes.env,
        projectId: 'audit',
        clientId: 'beta',
      );
      await cubit.load();
      await cubit.duplicate();
      expect(repository().calls.last, 'duplicate audit [2]');
      await cubit.close();
    });
  });

  group('new project', () {
    Future<TtProjectFormCubit> open({String? clientId = 'alpha'}) async {
      final cubit = TtProjectFormCubit(fakes.env, clientId: clientId);
      await cubit.load();
      return cubit;
    }

    test('takes the currency of the client and suggests a code', () async {
      final cubit = await open(clientId: 'beta');
      expect(cubit.state.form.currency, 'UZS');
      expect(cubit.suggestedCode('Сделка'), 'KL-SDLK-03/01');
      cubit.selectClient(alpha);
      expect(cubit.state.form.currency, 'USD');
      await cubit.close();
    });

    test('needs a client, a name and rates', () async {
      final cubit = await open(clientId: null);
      expect((await cubit.save()).$2, 'Выберите клиента');
      cubit.selectClient(alpha);
      expect((await cubit.save()).$2, contains('название'));
      cubit.edit(cubit.state.form.copyWith(name: 'Проект'));
      fakes.admin.billable = const [];
      await cubit.addMembers(const [_oleg]);
      expect((await cubit.save()).$2, 'Укажите ставку: Олег');
      expect(cubit.state.problem, isNotNull);
      cubit.setRate(4, 90, null);
      final (project, error) = await cubit.save();
      expect((project?.id, error), ('created', null));
      expect(repository().savedMembers, const [NewProjectMember(4, 90)]);
      expect(repository().savedTasks, defaultProjectTasks);
      expect(repository().calls.where((c) => c.startsWith('flat')), isEmpty);
      await cubit.close();
    });

    test('a common rate in another currency is not used', () async {
      final cubit = await open();
      cubit.edit(cubit.state.form.copyWith(name: 'Проект', currency: 'EUR'));
      await cubit.addMembers(const [_oleg]);
      expect(cubit.amountOf(cubit.state.members.single), isNull);
      expect((await cubit.save()).$2, 'Укажите ставку: Олег');
      cubit.edit(cubit.state.form.copyWith(currency: 'USD'));
      expect(cubit.amountOf(cubit.state.members.single), 120);
      await cubit.close();
    });

    test('one shared rate needs no personal rates', () async {
      final cubit = await open();
      cubit.edit(
        cubit.state.form.copyWith(
          name: 'Проект',
          projectRateMode: true,
          projectRate: () => 100,
        ),
      );
      await cubit.addMembers(const [_oleg]);
      expect(fakes.admin.calls, isEmpty);
      await cubit.save();
      expect(repository().savedMembers, const [NewProjectMember(4)]);
      cubit.edit(cubit.state.form.copyWith(projectRateMode: false));
      await pumpEventQueue();
      expect(cubit.state.members.single.rates, isNotNull);
      await cubit.close();
    });

    test('hourly registration is applied after creation', () async {
      final cubit = await open();
      cubit
        ..edit(cubit.state.form.copyWith(name: 'Проект'))
        ..setFlat(false);
      await cubit.save();
      expect(repository().calls.last, 'flat created false');
      repository().failures['flat'] = 'Нет связи';
      final (project, message) = await cubit.save();
      expect(project, isNotNull);
      expect(message, contains('Нет связи'));
      cubit.setTasks({'Emails'});
      expect(cubit.state.showsFlat, isFalse);
      expect((await cubit.save()).$2, isNull);
      await cubit.close();
    });

    test('a refused creation keeps the form', () async {
      repository().failures['createProject'] = 'Код занят';
      final cubit = await open();
      cubit.edit(cubit.state.form.copyWith(name: 'Проект'));
      expect(await cubit.save(), (null, 'Код занят'));
      expect(cubit.state.problem, 'Код занят');
      expect(cubit.state.saving, isFalse);
      await cubit.close();
    });

    test('a new client is selected at once', () async {
      final cubit = await open(clientId: null);
      expect(await cubit.addClient(const ClientDraft(name: 'Гамма')), isNull);
      expect(cubit.state.client?.name, 'Гамма');
      repository().failures['createClient'] = 'Занято';
      expect(await cubit.addClient(const ClientDraft(name: 'Х')), 'Занято');
      await cubit.close();
    });
  });

  group('project changes', () {
    Future<TtProjectFormCubit> open() async {
      final cubit = TtProjectFormCubit(fakes.env, project: deal);
      await cubit.load();
      await pumpEventQueue();
      repository().calls.clear();
      fakes.admin.calls.clear();
      return cubit;
    }

    test('untouched members and tasks stay as they are', () async {
      final cubit = await open();
      final (project, error) = await cubit.save();
      expect((project, error), (deal, null));
      expect(repository().calls, ['updateProject deal']);
      expect(fakes.admin.calls, isEmpty);
      await cubit.close();
    });

    test('adds before removing and registers newcomers', () async {
      final cubit = await open();
      await cubit.addMembers(const [_oleg]);
      cubit.removeMember(3);
      expect((await cubit.save()).$2, isNull);
      expect(repository().calls, [
        'updateProject deal',
        'add deal 4 null',
        'remove deal 3',
      ]);
      expect(fakes.admin.calls, contains('sync 4 null'));
      expect(cubit.state.savedIds, {2, 4});
      await cubit.close();
    });

    test('changes a rate at once or from a date', () async {
      final cubit = await open();
      cubit
        ..setRate(2, 150, null)
        ..setRate(3, 200, '2027-01-01');
      expect((await cubit.save()).$2, isNull);
      expect(repository().calls, ['updateProject deal', 'add deal 2 150.0']);
      expect(
        fakes.admin.calls,
        contains('change null billable 200 USD 2027-01-01..null deal'),
      );
      expect(cubit.state.members.every((m) => m.typed == null), isTrue);
      await cubit.close();
    });

    test('a dated change of a project rate names its source', () async {
      fakes.admin.billable = const [
        UserRate(
          id: 'own',
          kind: RateKind.billable,
          amount: 100,
          currency: 'USD',
          projectId: 'deal',
        ),
      ];
      final cubit = await open();
      cubit.setRate(2, 150, '2027-01-01');
      await cubit.save();
      expect(
        fakes.admin.calls,
        contains('change own billable 150 USD 2027-01-01..null deal'),
      );
      await cubit.close();
    });

    test('creates a rate when there is none in this currency', () async {
      fakes.admin.billable = const [];
      final cubit = await open();
      await cubit.addMembers(const [_oleg]);
      cubit.setRate(4, 80, null);
      await cubit.save();
      expect(
        fakes.admin.calls,
        contains('create billable 80 USD null..null deal'),
      );
      expect(repository().calls, ['updateProject deal', 'add deal 4 null']);
      await cubit.close();
    });

    test('partial failures are listed and can be retried', () async {
      final cubit = await open();
      await cubit.addMembers(const [_oleg]);
      repository().failures['add deal 4'] = 'Нет прав';
      final (project, message) = await cubit.save();
      expect(project, isNull);
      expect(message, contains('Олег: Нет прав'));
      expect(cubit.state.savedIds, {2, 3});
      repository().failures.clear();
      expect((await cubit.save()).$2, isNull);
      expect(cubit.state.savedIds, {2, 3, 4});
      await cubit.close();
    });

    test('the registration task changes only on request', () async {
      final cubit = await open();
      cubit.setFlat(false);
      await cubit.save();
      expect(repository().calls, ['updateProject deal', 'flat deal false']);
      repository().calls.clear();
      await cubit.save();
      expect(repository().calls, ['updateProject deal']);
      await cubit.close();
    });

    test('an unknown team is never changed', () async {
      repository().failures['members'] = 'Нет связи';
      final cubit = await open();
      expect(cubit.state.membersError, 'Нет связи');
      expect((await cubit.save()).$1, deal);
      expect(repository().calls, ['updateProject deal']);
      repository().failures.clear();
      await cubit.loadMembers();
      expect(cubit.state.membersError, isNull);
      expect(cubit.state.members, hasLength(2));
      await cubit.close();
    });
  });
}
