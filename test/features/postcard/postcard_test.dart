import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/postcard/data/postcard_seen_store.dart';
import 'package:kosta_legal/features/postcard/domain/firm_postcard.dart';
import 'package:kosta_legal/features/postcard/presentation/postcard_cubit.dart';
import 'package:kosta_legal/features/postcard/presentation/postcard_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _day = DateTime(2026, 8, 19, 10);

Future<PostcardSeenStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  return PostcardSeenStore(await SharedPreferences.getInstance());
}

void main() {
  test('only 19 August has a postcard and years are declined', () {
    expect(firmPostcardFor(DateTime(2026, 8, 18)), isNull);
    expect(firmPostcardFor(DateTime(2026, 7, 19)), isNull);
    final card = firmPostcardFor(_day)!;
    expect(card.coverTitle, '11 лет');
    expect(card.paragraphs.first, contains('11-й годовщиной'));
    expect(card.paragraphs.last, contains('С уважением'));
    expect(firmPostcardFor(DateTime(2036, 8, 19))!.coverTitle, '21 год');
    expect(firmPostcardFor(DateTime(2037, 8, 19))!.coverTitle, '22 года');
  });

  test('the card is shown once per account and year', () async {
    final store = await _store();
    var now = _day;
    final cubit = PostcardCubit(store, now: () => now);
    cubit.check('IT@kostalegal.com');
    expect(cubit.state?.years, 11);
    await cubit.dismiss();
    cubit.check('it@kostalegal.com');
    expect(cubit.state, isNull);
    cubit.check('other@kostalegal.com');
    expect(cubit.state, isNotNull);
    now = DateTime(2027, 8, 19);
    cubit.check('it@kostalegal.com');
    expect(cubit.state?.years, 12);
    cubit.check('smallmeetingroom@kostalegal.com');
    expect(cubit.state, isNull);
    await cubit.close();
  });

  testWidgets(
    'the seal opens the letter and thanks close it',
    (tester) async {
      final cubit = PostcardCubit(await _store(), now: () => _day);
      addTearDown(cubit.close);
      cubit.check('a@kostalegal.com');
      await tester.pumpWidget(MaterialApp(home: PostcardHost(cubit: cubit)));
      expect(find.text('партнёров и коллег'), findsOneWidget);
      expect(find.text('Спасибо'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Открыть открытку'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text('11 лет'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('11 лет'), findsNothing);
      expect(find.text('Уважаемые партнёры, коллеги!'), findsOneWidget);
      await tester.tap(find.text('Открыть заново'));
      await tester.pump();
      expect(find.text('партнёров и коллег'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Открыть открытку'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Спасибо'));
      await tester.pumpAndSettle();
      expect(find.text('Уважаемые партнёры, коллеги!'), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
