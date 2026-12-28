import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/files/file_view.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/utils/attendance_logic.dart';
import '../../domain/utils/camera_logic.dart';
import '../bloc/camera_cubit.dart';

enum _CameraAction { reload, import }

class AttendanceCameraCard extends StatefulWidget {
  const AttendanceCameraCard({
    super.key,
    required this.dateFrom,
    required this.dateTo,
    required this.canManage,
    required this.device,
    required this.onChanged,
  });

  final String dateFrom;
  final String dateTo;
  final bool canManage;
  final FileDevice device;
  final VoidCallback onChanged;

  @override
  State<AttendanceCameraCard> createState() => _AttendanceCameraCardState();
}

class _AttendanceCameraCardState extends State<AttendanceCameraCard> {
  late final AppLifecycleListener _lifecycle;
  int _revision = 0;
  int? _message;

  CameraCubit get _cubit => context.read<CameraCubit>();

  @override
  void initState() {
    super.initState();
    _revision = _cubit.state.revision;
    _message = _cubit.state.message?.id;
    _cubit.resume();
    _lifecycle = AppLifecycleListener(
      onShow: () => _cubit.resume(),
      onHide: () => _cubit.pause(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _openActions() async {
    final (from, to) = (widget.dateFrom, widget.dateTo);
    final action = await showAppActionSheet<_CameraAction>(
      context: context,
      title: 'Данные с камер',
      icon: Icons.videocam_outlined,
      actions: [
        AppSheetActionItem(
          value: _CameraAction.reload,
          icon: Icons.refresh_rounded,
          label: 'Обновить с камер',
          hint:
              'Отметки за '
              '${from == to ? formatDayHeading(from).split(', ').last : formatPeriodHeading(from, to)}',
        ),
        const AppSheetActionItem(
          value: _CameraAction.import,
          icon: Icons.upload_file_rounded,
          label: 'Импорт CSV',
          hint: 'Отчёт HCWebControl или iVMS',
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _CameraAction.reload:
        await _cubit.reload(dateFrom: from, dateTo: to);
      case _CameraAction.import:
        final List<LocalFile> files;
        try {
          files = await widget.device.pick(FileSource.file);
        } catch (_) {
          if (mounted) context.showAppMessage('Не удалось выбрать файл');
          return;
        }
        if (!mounted || files.isEmpty) return;
        final file = files.first;
        await _cubit.importCsv(
          path: file.path,
          name: file.name,
          size: file.size,
        );
    }
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<CameraCubit, CameraState>(
    listenWhen: (before, after) =>
        before.message != after.message || before.revision != after.revision,
    listener: (context, state) {
      if (state.message case final message? when message.id != _message) {
        _message = message.id;
        context.showAppMessage(message.text);
      }
      if (state.revision != _revision) {
        _revision = state.revision;
        widget.onChanged();
      }
    },
    builder: (context, state) {
      final scheme = Theme.of(context).colorScheme;
      final status = state.status;
      final (tone, poll) = status == null
          ? (CameraTone.idle, null)
          : cameraPollText(status);
      final (color, icon) = switch (tone) {
        CameraTone.idle => (scheme.onSurfaceVariant, Icons.videocam_outlined),
        CameraTone.ok => (const Color(0xFF16A34A), Icons.videocam_outlined),
        CameraTone.warning => (
          const Color(0xFFD97706),
          Icons.warning_amber_rounded,
        ),
        CameraTone.error => (scheme.error, Icons.error_outline_rounded),
      };
      final progress = state.work == CameraWork.importing
          ? 'Импортируем файл…'
          : state.reloading
          ? 'Загружаем отметки с камер…'
          : null;
      return Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          children: [
            if (progress == null)
              AppIcon(icon, size: 22, color: color)
            else
              const SizedBox.square(
                dimension: 22,
                child: AppSpinner(strokeWidth: 2),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Данные с камер',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (status != null)
                    AppHint(cameraStoredText(status))
                  else
                    AppHint(
                      state.failed
                          ? 'Состояние камер недоступно'
                          : 'Проверяем состояние…',
                    ),
                  if (progress ?? poll case final line?)
                    AppHint(
                      line,
                      error: progress == null && tone == CameraTone.error,
                    ),
                ],
              ),
            ),
            if (widget.canManage)
              IconButton(
                tooltip: 'Загрузка с камер',
                onPressed: state.busy ? null : _openActions,
                icon: const AppIcon(Icons.more_horiz_rounded),
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      );
    },
  );
}
