import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/tt_report_logic.dart';
import '../../domain/tt_report_period.dart';
import '../tt_report_ui.dart';
import 'tt_report_entry_card.dart';

Future<void> showTtEntryLog(
  BuildContext context, {
  required TtReportUserBreakdown person,
  required TtPeople people,
  required String title,
}) => showAppSheet<void>(
  context: context,
  expand: true,
  builder: (_) => TtEntryLogSheet(person: person, people: people, title: title),
);

class TtEntryLogSheet extends StatelessWidget {
  const TtEntryLogSheet({
    super.key,
    required this.person,
    required this.people,
    required this.title,
  });

  final TtReportUserBreakdown person;
  final TtPeople people;
  final String title;

  @override
  Widget build(BuildContext context) {
    final byProject = person.projects.isNotEmpty;
    final entries = byProject
        ? person.projects
        : ttSortEntries(person.entries).reversed.toList();
    return AppSheetLayout(
      header: AppSheetHeader(
        leading: people.avatar(person.userId, size: 36),
        title: person.name,
        subtitle: title,
        onClose: () => Navigator.of(context).pop(),
      ),
      scrollable: false,
      bodyPadding: const EdgeInsets.symmetric(horizontal: 14),
      body: entries.isEmpty
          ? const Center(child: AppHint('Записей нет'))
          : ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 12),
              itemCount: entries.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppHint(
                      [
                        ttFormatHours(person.hours),
                        if (person.amount > 0)
                          ttFormatMoney(person.amount, person.currency),
                        if (person.entriesTotal > 0)
                          ttPlural(
                            person.entriesTotal,
                            'запись',
                            'записи',
                            'записей',
                          ),
                        if (person.entriesTruncated)
                          'показаны последние ${person.entries.length}',
                      ].join(' · '),
                    ),
                  );
                }
                final entry = entries[i - 1];
                final newDay =
                    !byProject &&
                    (i == 1 || entries[i - 2].workDate != entry.workDate);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (newDay)
                        AppSectionTitle(
                          ttFormatShortIso(entry.workDate, withYear: true),
                        ),
                      TtReportEntryCard(
                        entry: entry,
                        people: people,
                        detailed: true,
                        showEmployee: false,
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
