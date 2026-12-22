import 'package:flutter/material.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/shell/stub_page.dart';

class TimeTrackingStubPage extends StatelessWidget {
  const TimeTrackingStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'Учёт времени', routeId: AppRoutes.timeTracking);
}

class ExpensesStubPage extends StatelessWidget {
  const ExpensesStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'Расходы', routeId: AppRoutes.expenses);
}

class TicketsStubPage extends StatelessWidget {
  const TicketsStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'IT-заявки', routeId: AppRoutes.tickets);
}

class CorrespondenceStubPage extends StatelessWidget {
  const CorrespondenceStubPage({super.key});

  @override
  Widget build(BuildContext context) => const StubPage(
    title: 'Корреспонденция',
    routeId: AppRoutes.correspondence,
  );
}

class AccountingStubPage extends StatelessWidget {
  const AccountingStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'Бухгалтерия', routeId: AppRoutes.accounting);
}

class KostaDailyStubPage extends StatelessWidget {
  const KostaDailyStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'Kosta Daily', routeId: AppRoutes.kostaDaily);
}

class KostaLegalAiStubPage extends StatelessWidget {
  const KostaLegalAiStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'Kosta Legal AI', routeId: AppRoutes.kostaLegalAi);
}

class AttendanceStubPage extends StatelessWidget {
  const AttendanceStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'Посещаемость', routeId: AppRoutes.attendance);
}

class CallScheduleStubPage extends StatelessWidget {
  const CallScheduleStubPage({super.key});

  @override
  Widget build(BuildContext context) => const StubPage(
    title: 'Расписание звонков',
    routeId: AppRoutes.callSchedule,
  );
}

class LegalHubStubPage extends StatelessWidget {
  const LegalHubStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'Legal Hub', routeId: AppRoutes.legalHub);
}

class FileManagerStubPage extends StatelessWidget {
  const FileManagerStubPage({super.key});

  @override
  Widget build(BuildContext context) => const StubPage(
    title: 'Файловый менеджер',
    routeId: AppRoutes.fileManager,
  );
}

class HrStubPage extends StatelessWidget {
  const HrStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'HR', routeId: AppRoutes.hr);
}

class FaqStubPage extends StatelessWidget {
  const FaqStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'FAQ', routeId: AppRoutes.faq);
}

class ItSecurityStubPage extends StatelessWidget {
  const ItSecurityStubPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const StubPage(title: 'IT-безопасность', routeId: AppRoutes.itSecurity);
}
