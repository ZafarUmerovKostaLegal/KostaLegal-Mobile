import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../../file_manager/domain/file_logic.dart';
import '../../../file_manager/presentation/files_ui.dart';
import '../../../vacation/domain/utils/vacation_logic.dart';
import '../../domain/security_logic.dart';
import '../../domain/security_models.dart';
import '../bloc/security_cubit.dart';
import '../security_ui.dart';

enum _Do { open, save, delete }

String _filesWord(int count) =>
    '$count ${vacationPlural(count, 'файл', 'файла', 'файлов')}';

class StorageTab extends StatefulWidget {
  const StorageTab({super.key, required this.env, required this.state});

  final SecurityEnv env;
  final SecurityState state;

  @override
  State<StorageTab> createState() => _StorageTabState();
}

class _StorageTabState extends State<StorageTab> {
  final _open = <DateTime?, bool>{};
  bool _busy = false;

  Future<void> _delete(
    List<StoredFile> files, {
    required String title,
    required String message,
  }) async {
    if (_busy) return;
    final cubit = context.read<SecurityCubit>();
    final sure = await showAppConfirmSheet(
      context: context,
      title: title,
      message: message,
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!sure || !mounted) return;
    setState(() => _busy = true);
    final error = await cubit.deleteFiles(files);
    if (!mounted) return;
    setState(() => _busy = false);
    context.showAppMessage(
      error ?? (files.length == 1 ? 'Файл удалён' : 'Файлы удалены'),
    );
  }

  Future<void> _deleteFile(StoredFile file) => _delete(
    [file],
    title: 'Удалить файл с диска?',
    message:
        '«${file.name}» будет удалён из хранилища, освободится '
        '${fileSizeLabel(file.size)}. '
        '${file.copies > 1 ? 'Файл встречается в журнале ${file.copies} ${vacationPlural(file.copies, 'раз', 'раза', 'раз')}, копия на диске одна. ' : ''}'
        'Записи журнала останутся.',
  );

  Future<void> _deleteMonth(StoredMonth month) {
    final filter = widget.state.filter;
    final narrowed = filter.userId != null || filter.query.trim().isNotEmpty;
    return _delete(
      month.files,
      title: 'Удалить файлы: ${monthLabel(month.month)}?',
      message:
          'С диска ${month.files.length == 1 ? 'будет удалён' : 'будут удалены'} '
          '${_filesWord(month.files.length)}'
          '${narrowed ? ' из показанных по фильтру' : ''}, '
          'освободится ${fileSizeLabel(storedBytes(month.files))}. '
          'Записи журнала останутся.',
    );
  }

  Future<void> _menu(StoredFile file) async {
    final action = await showAppActionSheet<_Do>(
      context: context,
      title: file.name,
      caption: 'Сохранённая копия',
      icon: Icons.storage_outlined,
      actions: const [
        AppSheetActionItem(
          value: _Do.open,
          icon: Icons.visibility_outlined,
          label: 'Просмотр',
        ),
        AppSheetActionItem(
          value: _Do.save,
          icon: Icons.download_rounded,
          label: 'Скачать',
        ),
        AppSheetActionItem(
          value: _Do.delete,
          icon: Icons.delete_outline_rounded,
          label: 'Удалить с диска',
          danger: true,
        ),
      ],
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _Do.open:
        await _preview(file);
      case _Do.save:
        await saveGuardFile(context, widget.env, id: file.id, name: file.name);
      case _Do.delete:
        await _deleteFile(file);
    }
  }

  Future<void> _preview(StoredFile file) => openGuardFile(
    context,
    widget.env,
    id: file.id,
    name: file.name,
    size: file.size,
  );

  @override
  Widget build(BuildContext context) {
    final storage = widget.state.storage;
    final filter = widget.state.filter;
    final data = storage.data;
    final files = storedFiles(data?.files ?? const [], filter);
    final narrowed = filter.userId != null || filter.query.trim().isNotEmpty;
    final rows = <Object>[];
    for (final (index, month) in storedMonths(files).indexed) {
      rows.add(month);
      if (_open[month.month] ?? index == 0) rows.addAll(month.files);
    }
    return FilesList(
      loading: storage.loading || _busy,
      error: storage.error,
      onRefresh: context.read<SecurityCubit>().loadStorage,
      count: rows.length,
      header: [
        if (data != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${fileSizeLabel(narrowed ? storedBytes(files) : data.total)}'
                  ' · ${_filesWord(files.length)}',
                  style: adminTitleStyle(context).copyWith(fontSize: 17),
                ),
                const SizedBox(height: 4),
                const AppHint(
                  'Копии файлов, которые сохранила программа. Удаление '
                  'освобождает диск, запись в журнале остаётся.',
                ),
              ],
            ),
          ),
      ],
      empty: AppEmptyState(
        icon: Icons.storage_outlined,
        title: narrowed && (data?.files.isNotEmpty ?? false)
            ? 'По этим фильтрам ничего нет'
            : 'В хранилище пока нет файлов',
      ),
      builder: (context, index) => switch (rows[index]) {
        final StoredMonth month => _month(month, first: index == 0),
        final row => _file(row as StoredFile),
      },
    );
  }

  Widget _month(StoredMonth month, {required bool first}) {
    final open = _open[month.month] ?? first;
    final title = monthLabel(month.month);
    return GroupHeader(
      key: ValueKey(month.month),
      title: title,
      summary:
          '${_filesWord(month.files.length)} · '
          '${fileSizeLabel(storedBytes(month.files))}',
      open: open,
      onTap: () => setState(() => _open[month.month] = !open),
      trailing: IconButton(
        tooltip: 'Удалить файлы: $title',
        onPressed: _busy ? null : () => _deleteMonth(month),
        icon: AppIcon(
          Icons.delete_sweep_outlined,
          size: 21,
          color: Theme.of(context).colorScheme.error,
        ),
      ),
    );
  }

  Widget _file(StoredFile file) {
    final others = file.users.length - 1;
    return FileRow(
      leading: FileBadge(kind: fileKindOf(file.name)),
      title: file.name,
      subtitle: joinFacts([
        fileSizeLabel(file.size),
        shortMoment(file.at),
        userLine(file.user),
        if (others > 0) 'ещё $others',
      ]),
      tags: [
        if (file.copies > 1)
          AppTag(label: 'В журнале ×${file.copies}', color: adminNeutral),
      ],
      onTap: () => _preview(file),
      trailing: IconButton(
        tooltip: 'Действия: ${file.name}',
        onPressed: () => _menu(file),
        icon: const AppIcon(Icons.more_vert_rounded, size: 20),
      ),
    );
  }
}
