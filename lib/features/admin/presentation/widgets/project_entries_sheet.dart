import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../time_tracking/domain/entities/time_entry.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';
import '../bloc/user_card_cubit.dart';

Future<void> showProjectEntriesSheet(
  BuildContext context, {
  required AdminProject project,
  required String period,
}) {
  final entries = context.read<UserCardCubit>().projectEntries(project.id)
    ..ignore();
  return showAppSheet<void>(
    context: context,
    expand: true,
    builder: (_) =>
        _EntriesSheet(project: project, period: period, entries: entries),
  );
}

class _EntriesSheet extends StatelessWidget {
  const _EntriesSheet({
    required this.project,
    required this.period,
    required this.entries,
  });

  final AdminProject project;
  final String period;
  final Future<List<TimeEntry>> entries;

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    scrollable: false,
    bodyPadding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
    header: AppSheetHeader(
      icon: Icons.receipt_long_outlined,
      title: project.label,
      subtitle: period,
    ),
    body: FutureBuilder(
      future: entries,
      builder: (context, snapshot) {
        final error = snapshot.error;
        if (error != null) {
          return Center(child: AppHint(userErrorText(error), error: true));
        }
        final rows = snapshot.data;
        if (rows == null) {
          return const Center(child: AppSpinner());
        }
        if (rows.isEmpty) {
          return const Center(child: AppHint('Записей за период нет'));
        }
        return ListView.separated(
          padding: const EdgeInsets.only(bottom: 12),
          itemCount: rows.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (_, index) => _Entry(rows[index]),
        );
      },
    ),
    footer: const AppSheetCancelButton(label: 'Закрыть'),
  );
}

class _Entry extends StatelessWidget {
  const _Entry(this.entry);

  final TimeEntry entry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.titleLine,
                style: adminTitleStyle(context).copyWith(fontSize: 14),
              ),
              const SizedBox(height: 2),
              Text(
                '${formatDay(entry.workDate)} · '
                '${entry.isBillable ? 'оплачиваемое' : 'неоплачиваемое'}',
                style: adminNoteStyle(context),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(formatHours(entry.hours), style: adminTitleStyle(context)),
      ],
    ),
  );
}
