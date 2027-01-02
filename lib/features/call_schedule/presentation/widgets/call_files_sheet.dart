import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/call_logic.dart';
import '../../domain/call_models.dart';
import '../bloc/call_files_cubit.dart';
import '../call_device.dart';
import 'call_event_sheet.dart';

class CallFilesSheet extends StatefulWidget {
  const CallFilesSheet({super.key, required this.device, required this.user});

  final CallDevice device;
  final User? user;

  @override
  State<CallFilesSheet> createState() => _CallFilesSheetState();
}

class _CallFilesSheetState extends State<CallFilesSheet> {
  CallFilesCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  Future<void> _upload() async {
    final cubit = _cubit;
    final CallLocalFile? file;
    try {
      file = await widget.device.pickFile();
    } catch (_) {
      if (mounted) context.showAppMessage('Не удалось открыть выбор файла');
      return;
    }
    if (file != null) await cubit.upload(file);
  }

  Future<void> _download(CallDayFile file) async {
    final document = await _cubit.download(file);
    if (document == null) return;
    var saved = false;
    try {
      saved = await widget.device.save(document);
    } catch (_) {
      if (mounted) context.showAppMessage('Не удалось сохранить файл');
      return;
    }
    if (saved && mounted) context.showAppMessage('Файл сохранён');
  }

  Future<void> _delete(CallDayFile file) async {
    final confirmed = await showAppConfirmSheet(
      context: context,
      title: 'Удалить файл?',
      message: '«${file.name}» пропадёт у всех.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (confirmed && mounted) await _cubit.delete(file);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<CallFilesCubit, CallFilesState>(
        builder: (context, state) => AppSheetLayout(
          bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          header: AppSheetHeader(
            icon: Icons.attach_file_rounded,
            title: 'Файлы дня',
            subtitle: callDateLong(_cubit.day),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.error case final error?) AppErrorBanner(error),
              if (state.loading && state.files.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: AppSpinner()),
                )
              else if (state.files.isEmpty && state.error == null)
                const AppEmptyState(
                  icon: Icons.attach_file_rounded,
                  title: 'Файлов на этот день нет',
                ),
              for (final file in state.files) _row(context, state, file),
            ],
          ),
          footer: AppSheetFooterButtons(
            primaryLabel: 'Добавить файл',
            secondaryLabel: 'Закрыть',
            onPrimary: state.busy ? null : _upload,
            busy: state.uploading,
            primaryFlex: 2,
          ),
        ),
      );

  Widget _row(BuildContext context, CallFilesState state, CallDayFile file) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          AppIcon(
            Icons.insert_drive_file_outlined,
            size: 22,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  callFileSize(file.size),
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (state.busyId == file.id)
            const SizedBox.square(
              dimension: 44,
              child: Center(
                child: SizedBox.square(
                  dimension: 18,
                  child: AppSpinner(strokeWidth: 2),
                ),
              ),
            )
          else ...[
            IconButton(
              tooltip: 'Скачать',
              onPressed: state.busy ? null : () => _download(file),
              icon: const AppIcon(Icons.download_rounded, size: 21),
            ),
            if (canDeleteCallFile(file, widget.user))
              IconButton(
                tooltip: 'Удалить',
                onPressed: state.busy ? null : () => _delete(file),
                icon: AppIcon(
                  Icons.delete_outline_rounded,
                  size: 21,
                  color: scheme.error,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
