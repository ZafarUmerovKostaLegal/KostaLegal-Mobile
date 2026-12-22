import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/shell/shell_modal_scrim.dart';

void main() {
  testWidgets('header is dimmed while a nested sheet or dialog is open', (
    tester,
  ) async {
    final observer = ShellModalObserver();
    addTearDown(observer.dispose);
    late BuildContext pageContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(56),
            child: ShellModalScrim(
              observer: observer,
              child: AppBar(title: const Text('Header')),
            ),
          ),
          body: Navigator(
            observers: [observer],
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (context) {
                pageContext = context;
                return const Text('Page');
              },
            ),
          ),
        ),
      ),
    );

    Finder scrim() => find.descendant(
      of: find.byType(ShellModalScrim),
      matching: find.byType(ColoredBox),
    );
    expect(scrim(), findsNothing);

    showModalBottomSheet<void>(
      context: pageContext,
      builder: (_) => const SizedBox(height: 200, child: Text('Sheet')),
    );
    await tester.pumpAndSettle();
    final box = tester.widget<ColoredBox>(scrim());
    expect(box.color.a, greaterThan(0.3));

    await tester.tap(find.text('Header'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Sheet'), findsNothing);
    expect(scrim(), findsNothing);

    showDialog<void>(
      context: pageContext,
      useRootNavigator: false,
      builder: (_) => const AlertDialog(content: Text('Dialog')),
    );
    await tester.pumpAndSettle();
    expect(scrim(), findsOneWidget);
    Navigator.of(pageContext).pop();
    await tester.pumpAndSettle();
    expect(scrim(), findsNothing);
  });

  testWidgets('header dims and clears frame by frame with the page', (
    tester,
  ) async {
    final observer = ShellModalObserver();
    addTearDown(observer.dispose);
    late BuildContext pageContext;
    var headersBuilt = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            SizedBox(
              height: 56,
              child: ShellModalScrim(
                observer: observer,
                child: _Header(onInit: () => headersBuilt++),
              ),
            ),
            Expanded(
              child: Navigator(
                observers: [observer],
                onGenerateRoute: (_) => MaterialPageRoute(
                  builder: (context) {
                    pageContext = context;
                    return const Text('Page');
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );

    List<Color?> header() => [
      for (final box in tester.widgetList<ColoredBox>(
        find.descendant(
          of: find.byType(ShellModalScrim),
          matching: find.byType(ColoredBox),
        ),
      ))
        box.color,
    ];
    List<Color?> page() => [
      for (final barrier in tester.widgetList<AnimatedModalBarrier>(
        find.byType(AnimatedModalBarrier),
      ))
        barrier.color.value,
    ];

    Future<void> compare() async {
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(header(), page(), reason: 'frame $i');
      }
    }

    void open() => showModalBottomSheet<void>(
      context: pageContext,
      builder: (_) => const SizedBox(height: 200),
    );

    open();
    await compare();
    expect(header().single!.a, greaterThan(0.3));

    open();
    await compare();
    expect(header(), hasLength(2));

    Navigator.of(pageContext).pop();
    await compare();
    expect(header(), hasLength(1));

    Navigator.of(pageContext).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(header().single!.a, greaterThan(0));
    await compare();
    expect(header(), isEmpty);
    expect(headersBuilt, 1);
  });
}

class _Header extends StatefulWidget {
  const _Header({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const Text('Header');
}
