import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/features/shell_stubs/presentation/pages/feature_stubs.dart';

void main() {
  const placeholders = <(Widget, String, String)>[
    (TimeTrackingStubPage(), 'Учёт времени', AppRoutes.timeTracking),
    (ExpensesStubPage(), 'Расходы', AppRoutes.expenses),
    (TicketsStubPage(), 'IT-заявки', AppRoutes.tickets),
    (CorrespondenceStubPage(), 'Корреспонденция', AppRoutes.correspondence),
    (AccountingStubPage(), 'Бухгалтерия', AppRoutes.accounting),
    (KostaDailyStubPage(), 'Kosta Daily', AppRoutes.kostaDaily),
    (KostaLegalAiStubPage(), 'Kosta Legal AI', AppRoutes.kostaLegalAi),
    (AttendanceStubPage(), 'Посещаемость', AppRoutes.attendance),
    (CallScheduleStubPage(), 'Расписание звонков', AppRoutes.callSchedule),
    (LegalHubStubPage(), 'Legal Hub', AppRoutes.legalHub),
    (FileManagerStubPage(), 'Файловый менеджер', AppRoutes.fileManager),
    (HrStubPage(), 'HR', AppRoutes.hr),
    (FaqStubPage(), 'FAQ', AppRoutes.faq),
    (ItSecurityStubPage(), 'IT-безопасность', AppRoutes.itSecurity),
  ];

  testWidgets('all placeholder adapters keep their title and route identity', (
    tester,
  ) async {
    for (final (page, title, route) in placeholders) {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
      expect(find.text(title), findsOneWidget);
      expect(find.text(route), findsOneWidget);
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byIcon(Icons.construction_outlined), findsOneWidget);
    }
  });
}
