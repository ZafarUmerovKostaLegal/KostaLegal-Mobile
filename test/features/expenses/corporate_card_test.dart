import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/expenses/domain/corporate_card.dart';

import 'expense_report_test_support.dart';

void main() {
  group('owner, kind and description', () {
    test('company and general partner expenses are shared', () {
      final company = expense(
        '1',
        type: 'company_expense',
        author: 'Khasanov N',
      );
      final general = expense(
        '2',
        type: 'partner_expense',
        subtype: 'partner_general',
        partner: 'Ахмаджонов А',
      );
      for (final e in [company, general]) {
        expect(corporateCardOwner(e), 'Общий');
        expect(corporateCardKind(e), 'общий');
        expect(belongsToCorporateCard(e, generalCardId), isTrue);
        expect(belongsToCorporateCard(e, officeCardId), isFalse);
      }
    });

    test('a known person is matched by name or email of either side', () {
      expect(
        corporateCardOwner(expense('1', partner: 'Григорян Ваге')),
        'Григорян В',
      );
      expect(
        corporateCardOwner(expense('2', authorEmail: 'SYunusov@x.uz')),
        'Юнусов Ш',
      );
      expect(
        corporateCardKind(expense('3', author: 'Григорян')),
        'офисный расход',
      );
      expect(corporateCardKind(expense('4', author: 'Dogonkin M')), '');
      expect(
        belongsToCorporateCard(expense('5', author: 'Dogonkin M'), 'dogonkin'),
        isTrue,
      );
    });

    test('an unknown partner keeps the name', () {
      final named = expense('1', type: 'partner_expense', partner: 'Иванов И');
      final unnamed = expense('2', type: 'partner_expense');
      expect(corporateCardOwner(named), 'Иванов И');
      expect(corporateCardOwner(unnamed), 'Расход партнера');
      expect(corporateCardKind(named), 'расход партнера');
    });

    test('an unmatched card payment belongs to the office card', () {
      final e = expense('1', payment: 'card', author: 'Иванов И');
      expect(corporateCardOwner(e), 'Карта офиса');
      expect(corporateCardDescription(e), 'обязательное по карте офиса');
      expect(belongsToCorporateCard(e, officeCardId), isTrue);
      expect(
        belongsToCorporateCard(
          expense('2', payment: 'card', author: 'Хасанов Н'),
          officeCardId,
        ),
        isFalse,
      );
    });

    test('description falls back to purpose and then to a dash', () {
      expect(
        corporateCardDescription(
          expense('1', description: ' Кофе ', purpose: 'Встреча'),
        ),
        'Кофе',
      );
      expect(
        corporateCardDescription(expense('2', purpose: 'Встреча')),
        'Встреча',
      );
      expect(corporateCardDescription(expense('3')), '—');
    });
  });

  group('filters', () {
    final rows = [
      expense('a', amount: 300, date: DateTime(2026, 3, 1), author: 'Хасанов'),
      expense(
        'b',
        amount: 100,
        date: DateTime(2026, 3, 5, 23),
        payment: 'card',
      ),
      expense(
        'c',
        amount: 200,
        date: DateTime(2026, 2, 1),
        type: 'partner_expense',
        partner: 'Петров',
        vendor: 'Shell',
      ),
      expense('d', amount: 50, comment: 'без даты'),
    ];
    List<String> ids(CorporateCardFilters f) => [
      for (final e in filterCorporateCard(rows, f)) e.id,
    ];

    test('sort by date and amount both ways', () {
      expect(ids(const CorporateCardFilters()), ['b', 'a', 'c', 'd']);
      expect(ids(const CorporateCardFilters(sort: CorporateCardSort.dateAsc)), [
        'd',
        'c',
        'a',
        'b',
      ]);
      expect(
        ids(const CorporateCardFilters(sort: CorporateCardSort.amountDesc)),
        ['a', 'c', 'b', 'd'],
      );
      expect(
        ids(const CorporateCardFilters(sort: CorporateCardSort.amountAsc)),
        ['d', 'b', 'c', 'a'],
      );
    });

    test('dates include both ends', () {
      expect(
        ids(
          CorporateCardFilters(
            from: DateTime(2026, 3, 1),
            to: DateTime(2026, 3, 5),
          ),
        ),
        ['b', 'a'],
      );
    });

    test('kind, empty kind, payment and search narrow the list', () {
      expect(ids(const CorporateCardFilters(kind: 'расход партнера')), ['c']);
      expect(ids(const CorporateCardFilters(kind: '')), ['b', 'd']);
      expect(ids(const CorporateCardFilters(payment: 'card')), ['b']);
      expect(ids(const CorporateCardFilters(search: ' SHELL ')), ['c']);
      expect(ids(const CorporateCardFilters(search: 'карта офиса')), ['b']);
    });

    test('active count ignores the card and the search', () {
      expect(
        const CorporateCardFilters(cardId: 'office', search: 'x').activeCount,
        0,
      );
      final f = const CorporateCardFilters(
        kind: '',
        payment: 'card',
      ).copyWith(dates: (DateTime(2026), null));
      expect(f.activeCount, 3);
      expect(f.copyWith(kind: () => null).activeCount, 2);
      expect(f.isDefault, isFalse);
    });
  });

  test('kinds are unique and queries cover three sources', () {
    expect(corporateCardKinds, ['расход партнера', 'общий', 'офисный расход']);
    expect(corporateCardQueries.map((q) => q.paymentMethod ?? q.expenseType), [
      'card',
      'partner_expense',
      'company_expense',
    ]);
  });
}
