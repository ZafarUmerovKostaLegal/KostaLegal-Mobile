import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_catalog.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_filters.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_models.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_report_logic.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_report_period.dart';

import 'tt_reports_test_support.dart';

void main() {
  group('periods', () {
    test('computes week, month, quarter, year and all ranges', () {
      final wed = DateTime(2026, 12, 16);
      expect(ttPeriodToDates(wed, TtPeriodGranularity.week), (
        dateFrom: '2026-12-14',
        dateTo: '2026-12-20',
      ));
      expect(ttPeriodToDates(wed, TtPeriodGranularity.month), (
        dateFrom: '2026-12-01',
        dateTo: '2026-12-31',
      ));
      expect(ttPeriodToDates(wed, TtPeriodGranularity.quarter), (
        dateFrom: '2026-10-01',
        dateTo: '2026-12-31',
      ));
      expect(ttPeriodToDates(wed, TtPeriodGranularity.year), (
        dateFrom: '2026-01-01',
        dateTo: '2026-12-31',
      ));
      expect(ttPeriodToDates(DateTime(2005), TtPeriodGranularity.all), (
        dateFrom: '2000-01-01',
        dateTo: '2005-01-01',
      ));
    });

    test('shifts periods and formats hours and money', () {
      expect(
        ttIsoDate(
          ttShiftPeriod(DateTime(2026, 12, 16), TtPeriodGranularity.month, 1),
        ),
        '2027-01-01',
      );
      expect(ttFormatHours(7.5), '7,5 ч');
      expect(ttFormatHours(40), '40 ч');
      expect(ttFormatMoney(12500, 'USD'), '12\u00A0500\u00A0USD');
      expect(ttFormatMoney(-42.5, 'UZS'), '−42,5\u00A0UZS');
    });
  });

  group('filters', () {
    final base = TtReportFilters(anchor: reportsToday);

    test('survive a round trip through json', () {
      final filters = base
          .withType(TtReportType.expenses)
          .copyWith(
            groupBy: TtReportGroupBy.categories,
            customFrom: '2026-11-03',
            customTo: '2026-11-09',
            userIds: const [2, 3],
            onlyMyProjects: true,
            includeFixedFee: false,
          );
      expect(
        TtReportFilters.fromJson(filters.toJson(), today: reportsToday),
        filters,
      );
    });

    test('fall back to defaults for broken json', () {
      expect(
        TtReportFilters.fromJson(const {
          'type': 'unknown',
          'groupBy': 7,
          'from': '2026-12-09',
          'to': '2026-12-01',
          'userIds': ['x'],
        }, today: reportsToday),
        base,
      );
    });

    test('partner sections drop the custom period', () {
      final weekly = base
          .copyWith(customFrom: '2026-01-01', customTo: '2026-02-01')
          .withSection(TtReportSection.weekly, reportsToday);
      expect(weekly.isCustom, isFalse);
      expect(weekly.range, (dateFrom: '2026-12-14', dateTo: '2026-12-20'));
      expect(weekly.isCurrentPeriod(reportsToday), isTrue);
      expect(weekly.shifted(-1).isCurrentPeriod(reportsToday), isFalse);
    });

    test('changing the type resets an unsupported grouping', () {
      final byCategory = base
          .withType(TtReportType.expenses)
          .copyWith(groupBy: TtReportGroupBy.categories);
      expect(
        byCategory.withType(TtReportType.time).groupBy,
        TtReportType.time.defaultGroup,
      );
    });
  });

  group('review', () {
    test('stage depends on the viewer', () {
      expect(ttReviewStage(null, reportsPartner), TtReviewStage.none);
      expect(
        ttReviewStage(confirmation('a'), reportsPartner),
        TtReviewStage.needsMySignature,
      );
      expect(
        ttReviewStage(confirmation('a'), reportsEmployee),
        TtReviewStage.sent,
      );
      final partly = confirmation('a', signed: [1], waiting: [3]);
      expect(ttReviewStage(partly, reportsPartner), TtReviewStage.signed);
      expect(ttReviewStage(partly, reportsEmployee), TtReviewStage.partial);
      expect(
        ttReviewStage(
          confirmation('a', status: 'fully_confirmed'),
          reportsPartner,
        ),
        TtReviewStage.confirmed,
      );
    });

    test('rights follow the author, the partner and the invoice', () {
      final item = confirmation('a', signed: [3], waiting: [1]);
      expect(canManageConfirmation(item, reportsPartner), isTrue);
      expect(canManageConfirmation(item, reportsEmployee), isFalse);
      expect(
        canManageConfirmation(
          confirmation('b', submittedBy: 5),
          reportsEmployee,
        ),
        isTrue,
      );
      expect(canRevokeSignature(item, 3, reportsPartner), isTrue);
      expect(canRevokeSignature(item, 3, reportsEmployee), isFalse);
      expect(
        canRevokeSignature(
          confirmation('c', signed: [1], invoiceId: 'i'),
          1,
          reportsPartner,
        ),
        isFalse,
      );
    });

    test('badge looks at overlapping confirmed reports only', () {
      TtRowBadge badge(List items, {String from = '2026-12-10'}) =>
          ttProjectBadge(
            projectId: 'p1',
            from: from,
            to: '2026-12-31',
            confirmed: [...items],
          );
      final done = confirmation('a', status: 'fully_confirmed');
      expect(badge([done]), TtRowBadge.confirmed);
      expect(badge([confirmation('a')]), TtRowBadge.none);
      expect(
        badge([
          confirmation(
            'b',
            status: 'fully_confirmed',
            from: '2026-11-01',
            to: '2026-11-30',
          ),
        ]),
        TtRowBadge.none,
      );
      expect(
        badge([
          done,
          confirmation('c', status: 'fully_confirmed', invoiceId: 'i'),
        ]),
        TtRowBadge.invoiced,
      );
    });

    test('filters confirmations by text and partner', () {
      final items = [
        confirmation('a'),
        confirmation('b', name: 'Бета', waiting: [3]),
      ];
      expect(ttFilterConfirmations(items, query: 'бет').single.id, 'b');
      expect(ttFilterConfirmations(items, partnerId: 1).single.id, 'a');
      expect(ttFilterConfirmations(items), hasLength(2));
    });
  });

  group('entries', () {
    test('finds duplicates and ignores voided or different rows', () {
      final keys = ttDuplicateKeys([
        reportEntry('a'),
        reportEntry('b', note: 'подготовка позиции, по делу!'),
        reportEntry('c', hours: 3),
        reportEntry('d', voided: true),
        reportEntry('e', userId: 3),
      ]);
      expect(keys, {'a', 'b'});
    });

    test('totals skip voided and split currencies', () {
      final totals = TtEntryTotals.of([
        reportEntry('a'),
        reportEntry('b', billable: false, hours: 1),
        reportEntry('c', voided: true),
      ]);
      expect(totals.count, 2);
      expect(totals.hours, 3);
      expect(totals.billableHours, 2);
      expect(totals.amounts, {'USD': 400});
    });

    test('team limits the selected people', () {
      const teams = [
        TtTeam(
          id: 't',
          name: 'Т',
          partnerAuthUserId: 1,
          memberAuthUserIds: [2, 1],
          isArchived: false,
        ),
      ];
      expect(ttTeamMemberIds(teams, 't'), [1, 2]);
      expect(ttTeamMemberIds(teams, 'x'), isEmpty);
      expect(ttEffectiveUserIds([2, 9], [1, 2]), [2]);
      expect(ttEffectiveUserIds([9], [1, 2]), [1, 2]);
      expect(ttEffectiveUserIds([9], []), [9]);
    });

    test('locks follow role, ownership and the closed week', () {
      final now = DateTime(2026, 12, 18, 10);
      String? lock(TtReportEntry entry, [Object? user]) => ttEntryLockReason(
        entry,
        user == null ? reportsEmployee : reportsPartner,
        now: now,
      );
      expect(lock(reportEntry('a', userId: 5)), isNull);
      expect(lock(reportEntry('a')), contains('Чужие'));
      expect(
        lock(reportEntry('a', userId: 5, date: '2026-10-01')),
        contains('закрыта'),
      );
      expect(lock(reportEntry('a', date: '2026-10-01'), 1), isNull);
      expect(lock(reportEntry('a', voided: true), 1), isNotNull);
    });

    test('note drops a repeated task name', () {
      expect(ttEntryNote('Анализ', 'Анализ'), '');
      expect(ttEntryNote('Анализ\nДетали', 'Анализ'), 'Детали');
      expect(ttEntryNote('Другое', 'Анализ'), 'Другое');
    });
  });
}
