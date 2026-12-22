import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/info/presentation/pages/help_page.dart';
import 'package:kosta_legal/features/info/presentation/pages/rules_page.dart';
import 'package:kosta_legal/features/info/presentation/widgets/info_mail_link.dart';

void main() {
  testWidgets('help and rules present their distinct localized content', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HelpPage())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Office tasks'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: RulesPage())),
    );
    await tester.pumpAndSettle();
    expect(find.text('How to submit requests correctly'), findsOneWidget);
    expect(find.text('Creating an IT ticket'), findsOneWidget);
    expect(find.text('Office tasks'), findsNothing);
  });

  testWidgets(
    'mail link dispatches a mailto URI without redundant feedback on success',
    (tester) async {
      const email = 'help@example.test';
      Uri? opened;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InfoMailLink(
              email: email,
              color: Colors.blue,
              launch: (uri) async {
                opened = uri;
                return true;
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text(email));
      await tester.pumpAndSettle();
      expect(opened, Uri.parse('mailto:$email'));
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets('mail link displays the address when a platform has no handler', (
    tester,
  ) async {
    const email = 'help@example.test';
    for (final throwing in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(throwing),
          home: Scaffold(
            body: InfoMailLink(
              email: email,
              color: Colors.blue,
              launch: (_) async {
                if (throwing) throw PlatformException(code: 'no_handler');
                return false;
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text(email));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(SnackBar), matching: find.text(email)),
        findsOneWidget,
      );
    }
  });
}
