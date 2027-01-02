import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/attendance_row.dart';
import '../../domain/entities/attendance_status.dart';
import '../../domain/utils/attendance_logic.dart';
import '../attendance_ui.dart';
import '../bloc/attendance_bloc.dart';
import '../bloc/attendance_state.dart';

Future<void> showAttendanceRowSheet({
  required BuildContext context,
  required String rowKey,
  required VoidCallback? onUpload,
}) {
  final bloc = context.read<AttendanceBloc>();
  return showAppSheet<void>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: bloc,
      child: _RowSheet(rowKey: rowKey, onUpload: onUpload),
    ),
  );
}

class _RowSheet extends StatelessWidget {
  const _RowSheet({required this.rowKey, required this.onUpload});

  final String rowKey;
  final VoidCallback? onUpload;

  Future<void> _open(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    var ok = false;
    try {
      ok =
          uri != null &&
          uri.hasScheme &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Фото объяснительной доступно в веб-версии'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<AttendanceBloc>();
    return BlocBuilder<AttendanceBloc, AttendanceState>(
      builder: (context, state) {
        final AttendanceRow? row = state.rowByKey(rowKey);
        if (row == null) {
          return const SizedBox(
            height: 160,
            child: Center(child: AppSpinner()),
          );
        }
        final scheme = Theme.of(context).colorScheme;
        final status = statusOf(row);
        final worked = workedTime(row, bloc.now());
        final canUpload =
            onUpload != null &&
            (status == AttendanceStatus.late ||
                status == AttendanceStatus.absent) &&
            (row.cameraEmployeeNo ?? '').isNotEmpty;
        final uploading = state.isUploading(row.key);

        return AppSheetLayout(
          header: AppSheetHeader(
            icon: status.icon,
            iconColor: status.color,
            caption: 'Посещаемость',
            title: row.name,
            subtitle: row.department,
          ),
          bodyPadding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          footer: const AppSheetCancelButton(label: 'Закрыть'),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    avatar: AppIcon(status.icon, size: 18, color: status.color),
                    label: Text(status.personLabel),
                    side: BorderSide(
                      color: status.color.withValues(alpha: 0.4),
                    ),
                    backgroundColor: softOf(context, status.color),
                    visualDensity: VisualDensity.compact,
                  ),
                  Text(
                    formatDayHeading(row.date),
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Fact(
                    icon: Icons.login_rounded,
                    label: 'Приход',
                    value: formatAttendanceTime(row.firstTime),
                    color: status == AttendanceStatus.late
                        ? status.color
                        : null,
                  ),
                  _Fact(
                    icon: Icons.logout_rounded,
                    label: 'Уход',
                    value: worked.noExit
                        ? 'нет'
                        : worked.ongoing
                        ? 'в офисе'
                        : formatAttendanceTime(row.lastTime),
                  ),
                  _Fact(
                    icon: Icons.timelapse_rounded,
                    label: 'Отработано',
                    value: formatWorked(worked.duration),
                  ),
                ],
              ),
              if (!row.isMapped) ...[
                const SizedBox(height: 12),
                Text(
                  'Пользователь камеры не привязан к учётной записи.',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (row.hasExplanation || canUpload) ...[
                const SizedBox(height: 20),
                Text(
                  'Объяснительная',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                if ((row.explanationText ?? '').isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.5,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(row.explanationText!),
                  ),
                if (row.explanationFileUrl case final url?) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _open(context, url),
                    icon: const AppIcon(Icons.image_outlined),
                    label: const Text('Открыть фото'),
                  ),
                ],
                if (canUpload) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: uploading ? null : onUpload,
                    icon: uploading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: AppSpinner(strokeWidth: 2),
                          )
                        : const AppIcon(Icons.upload_file_outlined),
                    label: Text(
                      uploading
                          ? 'Загрузка…'
                          : row.explanationFileUrl == null
                          ? 'Загрузить объяснительную'
                          : 'Заменить фото',
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            AppIcon(icon, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
