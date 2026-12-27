import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';
import '../bloc/admin_late_cubit.dart';

class AdminLateTab extends StatelessWidget {
  const AdminLateTab({super.key});

  Future<void> _openPhoto(BuildContext context, LateEmployee employee) {
    final photo = context.read<AdminLateCubit>().photo(
      employee.explanationPhoto!,
    )..ignore();
    return showAppSheet<void>(
      context: context,
      builder: (_) => _PhotoSheet(employee: employee, photo: photo),
    );
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AdminLateCubit, AdminLateState>(
        builder: (context, state) {
          final cubit = context.read<AdminLateCubit>();
          final report = state.report;
          final gutter = PageInsets.gutterOf(context);
          return Column(
            children: [
              ProgressSlot(active: state.loading && report != null),
              Expanded(
                child: RefreshIndicator.adaptive(
                  onRefresh: cubit.load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      2,
                      gutter,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      if (state.error != null)
                        AppErrorBanner(state.error!, onRetry: cubit.load),
                      if (report == null && state.loading)
                        const Padding(
                          padding: EdgeInsets.only(top: 72),
                          child: Center(child: AppSpinner()),
                        ),
                      if (report != null) ..._content(context, report),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );

  List<Widget> _content(BuildContext context, LateReport report) => [
    _Summary(report: report),
    const SizedBox(height: 10),
    if (report.late.isEmpty)
      AppEmptyState(
        icon: report.total == 0
            ? Icons.sensor_door_outlined
            : Icons.verified_outlined,
        title: report.total == 0
            ? 'Сегодня ещё нет отметок о приходе'
            : 'Опоздавших сегодня нет',
      ),
    for (final employee in report.late) ...[
      _LateTile(
        employee: employee,
        onPhoto: employee.explanationPhoto == null
            ? null
            : () => _openPhoto(context, employee),
      ),
      const SizedBox(height: 8),
    ],
  ];
}

class _Summary extends StatelessWidget {
  const _Summary({required this.report});

  final LateReport report;

  Widget _part(int count, Color color) => Expanded(
    flex: count,
    child: ColoredBox(color: color, child: const SizedBox.expand()),
  );

  @override
  Widget build(BuildContext context) {
    final late = report.late.length;
    return AdminCard(
      child: Column(
        children: [
          AdminStats([
            AdminStat('${report.total}', 'Пришли'),
            AdminStat('${report.onTime}', 'Вовремя', adminSuccess),
            AdminStat('$late', 'Опоздали', late > 0 ? adminWarning : null),
          ]),
          if (report.total > 0) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                child: Row(
                  children: [
                    if (report.onTime > 0) _part(report.onTime, adminSuccess),
                    if (report.onTime > 0 && late > 0) const SizedBox(width: 2),
                    if (late > 0) _part(late, adminWarning),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _delay(int minutes) {
  if (minutes < 60) return '+$minutes мин';
  final rest = minutes % 60;
  return rest == 0 ? '+${minutes ~/ 60} ч' : '+${minutes ~/ 60} ч $rest мин';
}

class _LateTile extends StatelessWidget {
  const _LateTile({required this.employee, required this.onPhoto});

  final LateEmployee employee;
  final VoidCallback? onPhoto;

  @override
  Widget build(BuildContext context) => AdminCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    employee.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: adminTitleStyle(context),
                  ),
                  if (employee.department.isNotEmpty)
                    Text(
                      employee.department,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: adminNoteStyle(context),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  DateFormat('HH:mm').format(employee.arrival),
                  style: adminTitleStyle(context),
                ),
                const SizedBox(height: 3),
                AppTag(
                  label: _delay(employee.minutesLate),
                  color: adminWarning,
                ),
              ],
            ),
          ],
        ),
        if (employee.explanation != null) ...[
          const SizedBox(height: 8),
          Text(employee.explanation!, style: adminNoteStyle(context)),
        ],
        if (onPhoto != null)
          TextButton.icon(
            onPressed: onPhoto,
            style: adminLinkStyle,
            icon: const AppIcon(Icons.image_outlined, size: 18),
            label: const Text('Открыть фото'),
          ),
      ],
    ),
  );
}

class _PhotoSheet extends StatelessWidget {
  const _PhotoSheet({required this.employee, required this.photo});

  final LateEmployee employee;
  final Future<Uint8List> photo;

  Widget _failure(Object? error) => Center(
    child: AppHint(
      error == null ? 'Не удалось показать фото' : userErrorText(error),
      error: true,
    ),
  );

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
    header: AppSheetHeader(
      icon: Icons.image_outlined,
      title: 'Объяснительная',
      subtitle: employee.name,
    ),
    body: SizedBox(
      height: min(440, MediaQuery.sizeOf(context).height * 0.5),
      child: FutureBuilder(
        future: photo,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _failure(snapshot.error);
          if (!snapshot.hasData) {
            return const Center(child: AppSpinner());
          }
          return InteractiveViewer(
            child: Image.memory(
              snapshot.data!,
              fit: BoxFit.contain,
              width: double.infinity,
              errorBuilder: (_, _, _) => _failure(null),
            ),
          );
        },
      ),
    ),
    footer: const AppSheetCancelButton(label: 'Закрыть'),
  );
}
