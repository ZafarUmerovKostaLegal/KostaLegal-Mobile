import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/info/model/faq_content.dart';
import 'package:kosta_legal/features/info/presentation/pages/faq_page.dart';

void main() {
  test('both languages have the same questions and search ignores ё', () {
    final ru = faqContent(const Locale('ru'));
    final en = faqContent(const Locale('en'));
    expect(ru.items, hasLength(12));
    expect(en.items, hasLength(ru.items.length));
    expect(en.facts, hasLength(ru.facts.length));
    expect(matchingFaq(ru.items, ' '), ru.items);
    expect(matchingFaq(ru.items, 'учётом'), isNotEmpty);
    expect(matchingFaq(ru.items, 'самолёт'), isEmpty);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('a question opens on tap and search opens every match', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1080, 2400)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      var opened = 0;
      final content = faqContent(const Locale('en'));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: FaqPage(onOpenSchedule: () => opened++)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text(content.schedule),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(content.schedule));
      await tester.tap(find.text(content.schedule));
      expect(opened, 1);

      final item = content.items.first;
      await tester.scrollUntilVisible(
        find.text(item.question),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text(item.question));
      await tester.pumpAndSettle();
      expect(find.text(item.answer), findsNothing);
      await tester.tap(find.text(item.question));
      await tester.pumpAndSettle();
      expect(find.text(item.answer), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, 5000));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'carry over');
      await tester.pumpAndSettle();
      expect(find.text(content.items.last.answer), findsOneWidget);
      expect(find.text(content.heroTitle), findsNothing);

      await tester.enterText(find.byType(EditableText), 'nothing here');
      await tester.pumpAndSettle();
      expect(find.text(content.empty), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('without access the schedule button is hidden', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: FaqPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(faqContent(const Locale('en')).schedule, skipOffstage: false),
      findsNothing,
    );
  });
}
