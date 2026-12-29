import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_logic.dart';
import '../bloc/uploads_cubit.dart';
import '../files_ui.dart';

class UploadsBar extends StatelessWidget {
  const UploadsBar({super.key, required this.queue});

  final UploadsCubit queue;

  @override
  Widget build(BuildContext context) => BlocBuilder<UploadsCubit, UploadsState>(
    bloc: queue,
    builder: (context, state) {
      if (state.items.isEmpty) return const SizedBox.shrink();
      final scheme = Theme.of(context).colorScheme;
      final attention = state.items.any(
        (item) =>
            item.status == UploadStatus.failed ||
            item.status == UploadStatus.duplicate,
      );
      final running = state.running;
      return PageGutter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: (attention && running == 0 ? filesAmber : scheme.primary)
                .withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => showAppSheet<void>(
                context: context,
                expand: true,
                builder: (_) => UploadsSheet(queue: queue),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                    child: Row(
                      children: [
                        const AppIcon(Icons.upload_rounded, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            running > 0
                                ? 'Загружается: $running · ${(state.progress * 100).floor()}%'
                                : attention
                                ? 'Загрузка требует внимания'
                                : 'Загрузка завершена',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (running == 0)
                          InkWell(
                            onTap: queue.clear,
                            borderRadius: BorderRadius.circular(14),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: AppIcon(
                                Icons.close_rounded,
                                size: 18,
                                semanticLabel: 'Скрыть загрузки',
                              ),
                            ),
                          )
                        else
                          const AppIcon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                  ),
                  if (running > 0)
                    LinearProgressIndicator(
                      value: state.progress,
                      minHeight: 3,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class UploadsSheet extends StatelessWidget {
  const UploadsSheet({super.key, required this.queue});

  final UploadsCubit queue;

  @override
  Widget build(BuildContext context) => BlocBuilder<UploadsCubit, UploadsState>(
    bloc: queue,
    builder: (context, state) => AppSheetLayout(
      scrollable: false,
      bodyPadding: const EdgeInsets.symmetric(horizontal: 14),
      header: AppSheetHeader(
        icon: Icons.upload_rounded,
        title: 'Загрузка файлов',
        subtitle: state.running > 0
            ? 'Не закрывайте приложение до конца загрузки'
            : 'Всего файлов: ${state.items.length}',
      ),
      body: state.items.isEmpty
          ? const Center(child: AppHint('Загрузок нет'))
          : ListView(
              children: [
                for (final item in state.items.reversed)
                  _UploadRow(item: item, queue: queue),
              ],
            ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Закрыть',
        onPrimary: () => Navigator.pop(context),
        secondaryLabel: 'Очистить',
        onSecondary: queue.clear,
      ),
    ),
  );
}

class _UploadRow extends StatelessWidget {
  const _UploadRow({required this.item, required this.queue});

  final UploadItem item;
  final UploadsCubit queue;

  @override
  Widget build(BuildContext context) {
    final size = fileSizeLabel(item.file.size);
    final active = item.status == UploadStatus.active;
    final text = switch (item.status) {
      UploadStatus.queued => 'В очереди · $size',
      UploadStatus.active => '${fileSizeLabel(item.sent)} из $size',
      _ => item.message,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FileRow(
            leading: FileBadge(kind: fileKindOf(item.file.name)),
            title: item.file.name,
            subtitleLines: 4,
            subtitle: '$text\n${item.place}',
            trailing: item.running
                ? RowButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Отменить: ${item.file.name}',
                    onPressed: () => queue.cancel(item.id),
                  )
                : item.status == UploadStatus.done
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: AppIcon(
                      Icons.check_circle_rounded,
                      size: 21,
                      color: filesGreen,
                    ),
                  )
                : null,
          ),
          if (active)
            LinearProgressIndicator(
              value: item.file.size == 0 ? null : item.sent / item.file.size,
              minHeight: 3,
            ),
          if (!item.running && item.status != UploadStatus.done)
            TextButton(
              onPressed: () => queue.retry(item.id),
              child: Text(
                item.status == UploadStatus.duplicate
                    ? 'Загрузить копию'
                    : 'Повторить',
              ),
            ),
        ],
      ),
    );
  }
}
