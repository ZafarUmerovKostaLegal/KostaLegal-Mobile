import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/timesheet_project_option.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_partner_confirmation.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_filters.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_models.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_report_logic.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_confirmations_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_report_builder_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_report_preview_cubit.dart';

import 'tt_reports_test_support.dart';

void main() {
  late FakeReports reports;
  late FakeTracking tracking;

  setUp(() {
    reports = FakeReports();
    tracking = FakeTracking();
  });

  group('builder', () {
    TtReportBuilderCubit build({
      MemoryReportPrefs? prefs,
      User user = reportsPartner,
    }) {
      final cubit = TtReportBuilderCubit(
        reports: reports,
        tracking: tracking,
        today: reportsToday,
        prefs: prefs,
        user: user,
        searchDelay: Duration.zero,
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('loads rows and remembers filters', () async {
      final prefs = MemoryReportPrefs();
      final cubit = build(prefs: prefs);
      await cubit.start();
      expect(cubit.state.rows.single.title, 'Сделка Альфа');
      expect(reports.queries.single.dateFrom, '2026-12-01');

      await cubit.apply(cubit.state.filters.shifted(-1));
      expect(reports.queries.last.dateFrom, '2026-11-01');
      expect(prefs.saved, cubit.state.filters);

      final calls = reports.queries.length;
      await cubit.apply(cubit.state.filters);
      expect(reports.queries, hasLength(calls));
    });

    test('my projects are sent as project ids', () async {
      final cubit = build();
      await cubit.apply(cubit.state.filters.copyWith(onlyMyProjects: true));
      expect(tracking.calls, ['projects 1']);
      expect(reports.queries.last.projectIds, ['p1']);
    });

    test('no accessible projects means an empty report', () async {
      tracking.projects = const [];
      final cubit = build();
      await cubit.apply(cubit.state.filters.copyWith(onlyMyProjects: true));
      expect(reports.queries, isEmpty);
      expect(cubit.state.rows, isEmpty);
      expect(cubit.state.noMyProjects, isTrue);
    });

    test('many projects are filtered on the device', () async {
      tracking.projects = [
        for (var i = 0; i < 200; i++)
          TimesheetProjectOption(
            id: 'm$i',
            name: 'M$i',
            clientName: '',
            clientId: '',
          ),
      ];
      reports.rows = [
        reportRow(id: 'm3', title: 'Мой'),
        reportRow(id: 'x', title: 'Чужой'),
      ];
      final cubit = build();
      await cubit.apply(cubit.state.filters.copyWith(onlyMyProjects: true));
      expect(reports.queries.last.projectIds, isEmpty);
      expect(cubit.state.rows.single.title, 'Мой');
      expect(cubit.state.visibleTotals, isNull);
    });

    test('loads more pages and searches across all of them', () async {
      reports.pages = 2;
      final cubit = build();
      await cubit.load();
      expect(cubit.state.hasMore, isTrue);
      await cubit.loadMore();
      expect(cubit.state.rows, hasLength(2));
      expect(cubit.state.hasMore, isFalse);

      await cubit.load();
      cubit.search('альфа');
      await cubit.stream.firstWhere((s) => s.foundRows != null);
      expect(cubit.state.visibleRows, hasLength(2));
      cubit.search('нет такого');
      expect(cubit.state.visibleRows, isEmpty);
    });

    test('shows the error and recovers', () async {
      reports.reportError = reportsOffline;
      final cubit = build();
      await cubit.load();
      expect(cubit.state.error, 'Нет связи с сервером');
      reports.reportError = null;
      await cubit.load();
      expect(cubit.state.error, isNull);
    });

    test('submits a project once and picks up its review', () async {
      final cubit = build();
      await cubit.start();
      expect(await cubit.submit(cubit.state.rows.single), isTrue);
      expect(reports.calls, ['submit p1 2026-12-01 2026-12-31']);
      expect(cubit.state.reviewOf('p1')?.id, 'new');
      expect(cubit.state.message, contains('отправлен'));
      expect(cubit.canSubmit, isTrue);
      expect(build(user: reportsEmployee).canSubmit, isFalse);
    });

    test('preview of a client opens its projects', () async {
      final cubit = build();
      await cubit.apply(
        cubit.state.filters.copyWith(groupBy: TtReportGroupBy.clients),
      );
      final args = cubit.previewArgs(cubit.state.rows.single);
      expect(args.clientId, 'k1');
      expect(args.projectId, '');
      expect(args.filters.groupBy, TtReportGroupBy.projects);
    });
  });

  group('confirmations', () {
    test('pending filters by scope and priority', () async {
      reports.pending = [
        confirmation('a'),
        confirmation('b', priority: TtReviewPriority.red),
      ];
      final cubit = TtPendingReportsCubit(
        reports: reports,
        user: reportsPartner,
      );
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.counts?.all, 2);
      await cubit.filterPriority(TtReviewPriority.red);
      expect(cubit.state.items.single.id, 'b');
      await cubit.setScope(all: true);
      expect(reports.pendingCalls.last, (
        all: true,
        priority: TtReviewPriority.red,
        page: 1,
      ));
    });

    test('signing refreshes the list and reports a change', () async {
      reports.pending = [confirmation('a')];
      final cubit = TtPendingReportsCubit(
        reports: reports,
        user: reportsPartner,
      );
      addTearDown(cubit.close);
      await cubit.load();
      await cubit.sign(cubit.state.items.single);
      expect(cubit.state.items, isEmpty);
      expect(cubit.state.changes, 1);
      expect(cubit.state.busy, isEmpty);
      expect(cubit.state.message, contains('подтверждён'));
    });

    test('a failed action keeps the list and frees the card', () async {
      reports
        ..pending = [confirmation('a')]
        ..actionError = reportsOffline;
      final cubit = TtPendingReportsCubit(
        reports: reports,
        user: reportsPartner,
      );
      addTearDown(cubit.close);
      await cubit.load();
      await cubit.delete(cubit.state.items.single);
      expect(cubit.state.items, hasLength(1));
      expect(cubit.state.changes, 0);
      expect(cubit.state.busy, isEmpty);
      expect(cubit.state.message, 'Нет связи с сервером');
    });

    test('exports the confirmed period of one project', () async {
      final cubit = TtPendingReportsCubit(reports: reports);
      addTearDown(cubit.close);
      final file = await cubit.export(
        confirmation('a', from: '2026-11-02', to: '2026-11-08'),
      );
      expect(file, isNotNull);
      final (query, format) = reports.exports.single;
      expect(format, TtExportFormat.xlsx);
      expect(query.projectIds, ['p1']);
      expect([query.dateFrom, query.dateTo], ['2026-11-02', '2026-11-08']);
    });

    test('confirmed list switches between the year and the archive', () async {
      final cubit = TtConfirmedReportsCubit(
        reports: reports,
        today: reportsToday,
        user: reportsPartner,
      );
      addTearDown(cubit.close);
      await cubit.load();
      expect(reports.confirmedCalls.last, (
        from: '2026-01-01',
        to: '2026-12-18',
        before: null,
      ));
      await cubit.showArchive(archive: true);
      expect(reports.confirmedCalls.last, (from: null, to: null, before: null));
      await cubit.showArchive(archive: false);
      await cubit.setPeriod('2026-03-01', '2026-03-31');
      expect(cubit.isDefaultPeriod, isFalse);
      await cubit.resetPeriod();
      expect(cubit.isDefaultPeriod, isTrue);
    });

    test('comments update the card in place', () async {
      reports.pending = [confirmation('a')];
      final cubit = TtPendingReportsCubit(reports: reports);
      addTearDown(cubit.close);
      await cubit.load();
      cubit.commentsChanged('a', const [
        TtReportComment(id: '1', authorId: 1, text: 'Готово', createdAt: ''),
      ]);
      expect(cubit.state.items.single.commentsCount, 1);
      expect(cubit.state.items.single.lastComment?.text, 'Готово');
    });
  });

  group('preview', () {
    TtReportPreviewCubit build({TtReportPreviewArgs? args}) {
      final cubit = TtReportPreviewCubit(
        reports: reports,
        tracking: tracking,
        settings: FakeTeams(),
        args:
            args ??
            TtReportPreviewArgs(
              filters: TtReportFilters(anchor: reportsToday),
              projectId: 'p1',
              projectName: 'Сделка Альфа',
            ),
        today: reportsToday,
        user: reportsPartner,
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('loads every page, duplicates, teams and scope names', () async {
      reports
        ..pages = 2
        ..scopes = {'#FFF2CC': 'Суд'}
        ..rows = [
          reportRow(entries: [reportEntry('a'), reportEntry('b')]),
        ];
      final cubit = build();
      await cubit.start();
      expect(reports.queries.map((q) => q.page), [1, 2]);
      expect(reports.queries.first.projectIds, ['p1']);
      expect(cubit.state.entries, hasLength(4));
      expect(cubit.state.duplicates, {'a', 'b'});
      expect(cubit.state.teams, hasLength(1));
      expect(cubit.state.scopes, {'#FFF2CC': 'Суд'});
      expect(cubit.state.reviewLoaded, isTrue);
    });

    test('team filter becomes a list of people', () async {
      final cubit = build();
      await cubit.start();
      await cubit.applyScope(
        userIds: const [],
        teamId: 'team',
        project: cubit.state.project,
      );
      expect(reports.queries.last.userIds, [1, 2]);
      final calls = reports.queries.length;
      await cubit.applyScope(
        userIds: const [],
        teamId: 'team',
        project: cubit.state.project,
      );
      expect(reports.queries, hasLength(calls));
      await cubit.applyScope(userIds: const [], teamId: '', project: null);
      expect(reports.queries, hasLength(calls + 1));
      expect(reports.queries.last.projectIds, isEmpty);
    });

    test('submits and then signs the same review', () async {
      final cubit = build();
      await cubit.start();
      expect(await cubit.sign(), isFalse);
      expect(await cubit.submit(cubit.state.project!), isTrue);
      expect(
        ttReviewStage(cubit.state.review, reportsPartner),
        TtReviewStage.needsMySignature,
      );
      expect(await cubit.sign(), isTrue);
      expect(reports.calls.last, 'confirm new');
      expect(cubit.state.review?.isFullyConfirmed, isTrue);
      expect(cubit.state.changes, 2);
    });

    test('reassigning copies the entry and releases the old one', () async {
      final cubit = build();
      await cubit.start();
      expect(await cubit.reassignEntry(cubit.state.entries.single, 3), isTrue);
      expect(tracking.calls, ['create 3']);
      expect(tracking.created.single.durationSeconds, 7200);
      expect(reports.calls, ['release 2 p1-e1']);
    });

    test('a failed release removes the copy', () async {
      final cubit = build();
      await cubit.start();
      reports.actionError = reportsOffline;
      expect(await cubit.reassignEntry(cubit.state.entries.single, 3), isFalse);
      expect(tracking.calls, ['create 3', 'delete 3 copy']);
      expect(cubit.state.message, 'Нет связи с сервером');

      tracking.failDelete = true;
      await cubit.reassignEntry(cubit.state.entries.single, 3);
      expect(cubit.state.message, contains('вручную'));
    });

    test('edits report failures and free the screen', () async {
      final cubit = build();
      await cubit.start();
      tracking.failure = const ServerFailure('Неделя закрыта');
      expect(
        await cubit.saveEntry(
          cubit.state.entries.single,
          const PatchTimeEntryParams(entryId: 'p1-e1'),
        ),
        isFalse,
      );
      expect(cubit.state.message, 'Неделя закрыта');
      expect(cubit.state.busy, isFalse);
      expect(cubit.state.changes, 0);
    });

    test('a confirmed report is read only', () async {
      final cubit = build(
        args: TtReportPreviewArgs.ofConfirmation(
          confirmation('a', status: 'fully_confirmed'),
        ),
      );
      await cubit.start();
      expect(cubit.args.readOnly, isTrue);
      expect(await cubit.deleteEntry(cubit.state.entries.single), isFalse);
      expect(tracking.calls, isEmpty);
    });

    test('colour and scope name are saved', () async {
      final cubit = build();
      await cubit.start();
      await cubit.colorEntry(cubit.state.entries.single, '#FFF2CC');
      expect(await cubit.nameScope('#FFF2CC', 'Суд'), isTrue);
      expect(reports.calls, ['color 2 p1-e1 #FFF2CC', 'scope p1 #FFF2CC Суд']);
      expect(cubit.state.scopes['#FFF2CC'], 'Суд');
    });
  });
}
