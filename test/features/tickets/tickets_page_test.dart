import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_state.dart';
import 'package:kosta_legal/features/tickets/domain/entities/ticket.dart';
import 'package:kosta_legal/features/tickets/presentation/bloc/tickets_list_bloc.dart';
import 'package:kosta_legal/features/tickets/presentation/pages/tickets_page.dart';

import 'ticket_bloc_test.dart' show FakeTickets, sample;

class _Auth extends Cubit<AuthState> implements AuthBloc {
  _Auth(String role)
    : super(
        AuthAuthenticated(
          User(id: 7, email: 'u@example.test', displayName: 'U', role: role),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Statuses extends FakeTickets {
  @override
  Future<List<TicketLookupItem>> getStatuses() async => const [
    TicketLookupItem(value: 'new', label: 'Новый'),
    TicketLookupItem(value: 'closed', label: 'Закрыт'),
  ];

  @override
  Future<List<TicketLookupItem>> getPriorities() async => const [
    TicketLookupItem(value: 'medium', label: 'Средний'),
    TicketLookupItem(value: 'high', label: 'Высокий'),
  ];
}

Future<TicketsListBloc> _pump(
  WidgetTester tester,
  String role, {
  bool createOnOpen = false,
}) async {
  tester.view
    ..physicalSize = const Size(420, 1200)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = _Statuses()
    ..listing = () async => [
      sample,
      sample.copyWith(theme: 'VPN', status: 'closed', priority: 'high'),
    ];
  final bloc = TicketsListBloc(repository: repo);
  final auth = _Auth(role);
  addTearDown(bloc.close);
  addTearDown(auth.close);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: auth),
        BlocProvider.value(value: bloc),
      ],
      child: MaterialApp(
        home: Scaffold(body: TicketsPage(createOnOpen: createOnOpen)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return bloc;
}

void main() {
  testWidgets('createOnOpen shows the create form only when it is allowed', (
    tester,
  ) async {
    await _pump(tester, 'Сотрудник');
    expect(find.byType(BottomSheet), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pump(tester, 'Сотрудник', createOnOpen: true);
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pump(tester, 'IT отдел', createOnOpen: true);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('KPI filter, search, filters sheet and empty result', (
    tester,
  ) async {
    await _pump(tester, 'Сотрудник');
    expect(find.text('Мои тикеты'), findsOneWidget);
    expect(find.text('Активных 1 из 2'), findsOneWidget);
    expect(find.text('Printer'), findsOneWidget);
    expect(find.text('VPN'), findsOneWidget);
    expect(find.byTooltip('Новый тикет'), findsOneWidget);

    await tester.tap(find.text('Закрыто'));
    await tester.pumpAndSettle();
    expect(find.text('Printer'), findsNothing);
    expect(find.widgetWithText(InputChip, 'Закрыт'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(InputChip, 'Закрыт'),
        matching: find.byIcon(Icons.clear),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Printer'), findsOneWidget);

    await tester.tap(find.byTooltip('Фильтры'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Высокий'));
    await tester.tap(find.text('Показать'));
    await tester.pumpAndSettle();
    expect(find.text('Printer'), findsNothing);
    expect(find.text('VPN'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nothing');
    await tester.pumpAndSettle();
    expect(find.text('Ничего не найдено'), findsOneWidget);
    await tester.tap(find.text('Сбросить всё'));
    await tester.pumpAndSettle();
    expect(find.text('Printer'), findsOneWidget);
  });

  testWidgets('IT sees all tickets with authors and no create button', (
    tester,
  ) async {
    await _pump(tester, 'IT отдел');
    expect(find.text('Все тикеты'), findsOneWidget);
    expect(find.text('User 7'), findsNWidgets(2));
    expect(find.byTooltip('Новый тикет'), findsNothing);
  });
}
