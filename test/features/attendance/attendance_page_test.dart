import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/attendance/domain/entities/attendance_status.dart';
import 'package:kosta_legal/features/attendance/presentation/bloc/attendance_bloc.dart';
import 'package:kosta_legal/features/attendance/presentation/pages/attendance_page.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_state.dart';

import 'attendance_bloc_test.dart';

class _Authenticated extends Cubit<AuthState> implements AuthBloc {
  _Authenticated([String role = 'администратор'])
    : super(
        AuthAuthenticated(
          User(
            id: 5,
            email: 'admin@example.test',
            displayName: 'Admin',
            role: role,
          ),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('an office manager only views and explains their own row', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(430, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = FakeAttendance()
      ..rows = [
        lateRow,
        row(
          'Mine',
          status: AttendanceStatus.late,
          appUserId: 5,
          first: DateTime(2026, 1, 2, 9, 50),
        ),
      ];
    final bloc = AttendanceBloc(
      repository: repo,
      today: () => day,
      now: () => DateTime(2026, 1, 2, 20),
    );
    final auth = _Authenticated('Офис менеджер');
    addTearDown(bloc.close);
    addTearDown(auth.close);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: auth),
          BlocProvider<AttendanceBloc>.value(value: bloc),
        ],
        child: const MaterialApp(home: Scaffold(body: AttendancePage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Настройки рабочего дня'), findsNothing);

    await tester.tap(find.text('Alice'));
    await tester.pumpAndSettle();
    expect(find.text('Опоздал'), findsOneWidget);
    expect(find.text('Загрузить объяснительную'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mine'));
    await tester.pumpAndSettle();
    expect(find.text('Загрузить объяснительную'), findsOneWidget);
  });

  testWidgets('day, filters, details sheet and month summary', (tester) async {
    tester.view
      ..physicalSize = const Size(430, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = FakeAttendance()
      ..periodRows = [
        row(
          'Alice',
          date: '2026-01-01',
          status: AttendanceStatus.late,
          first: DateTime(2026, 1, 1, 9, 40),
          last: DateTime(2026, 1, 1, 18),
        ),
        row('Bob', date: '2026-01-01', first: DateTime(2026, 1, 1, 9)),
      ];
    final bloc = AttendanceBloc(
      repository: repo,
      today: () => day,
      now: () => DateTime(2026, 1, 2, 20),
    );
    final auth = _Authenticated();
    addTearDown(bloc.close);
    addTearDown(auth.close);
    var picks = 0;
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: auth),
          BlocProvider<AttendanceBloc>.value(value: bloc),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AttendancePage(
              pickExplanation: () async {
                picks++;
                return (path: 'picked.png', name: 'scan.png');
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Пятница, 2 января'), findsOneWidget);
    expect(find.text('Сегодня'), findsOneWidget);
    expect(find.text('Partner'), findsNothing);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.textContaining('09:40', findRichText: true), findsOneWidget);
    expect(find.byTooltip('Настройки рабочего дня'), findsOneWidget);

    await tester.tap(find.text('Вовремя'));
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsNothing);
    expect(find.byIcon(Icons.filter_alt_rounded), findsOneWidget);
    await tester.tap(find.text('Вовремя'));
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsOneWidget);

    await tester.tap(find.byTooltip('Сотрудники'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Bob'));
    await tester.pump();
    await tester.tap(find.text('Показать (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsNothing);
    expect(find.widgetWithText(InputChip, 'Bob'), findsOneWidget);
    await tester.tap(find.text('Все сотрудники'));
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsOneWidget);

    await tester.tap(find.text('Alice'));
    await tester.pumpAndSettle();
    expect(find.text('Опоздал'), findsOneWidget);
    await tester.tap(find.text('Загрузить объяснительную'));
    await tester.pumpAndSettle();
    expect(picks, 1);
    expect(repo.uploads.single.$2, 'cam-9');
    expect(find.text('Объяснительная загружена'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Пятница, 2 января'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Месяц'));
    await tester.pumpAndSettle();
    expect(find.text('1 янв. — 31 янв. 2026'), findsOneWidget);
    expect(repo.periodCalls.single, ('2026-01-01', '2026-01-31'));
    expect(find.text('Сводка'), findsOneWidget);
    expect(find.text('Опозданий'), findsOneWidget);
    expect(find.text('1 опозд.'), findsOneWidget);
    await tester.tap(find.text('1 опозд.'));
    await tester.pumpAndSettle();
    expect(find.text('Сводка'), findsNothing);
    expect(find.text('Чт, 1 января'), findsOneWidget);
    expect(find.text('Bob'), findsNothing);
  });
}
