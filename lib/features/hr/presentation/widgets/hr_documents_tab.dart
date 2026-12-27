import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/files/file_device.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../file_manager/domain/file_logic.dart';
import '../../../file_manager/domain/file_models.dart';
import '../../../file_manager/presentation/files_ui.dart';
import '../../../file_manager/presentation/pages/file_viewer_page.dart';
import '../../../vacation/domain/entities/vacation_models.dart';
import '../../../vacation/domain/utils/vacation_logic.dart';
import '../../domain/hr_logic.dart';
import '../../domain/hr_models.dart';
import '../bloc/hr_card_cubit.dart';
import '../hr_ui.dart';
import 'hr_photo_actions.dart';

enum _Do { open, save, photo, delete }

typedef _Fetch = Future<HrContent> Function();

class HrDocumentsTab extends StatelessWidget {
  const HrDocumentsTab({super.key, required this.env, required this.state});

  final HrEnv env;
  final HrCardState state;

  Future<void> _open(
    BuildContext context,
    String name,
    int size,
    _Fetch fetch,
  ) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => FileViewerPage(
        device: env.device,
        name: name,
        size: size,
        bytes: fetch,
        onSave: (context, loaded) =>
            _save(context, name, loaded == null ? fetch : () async => loaded),
      ),
    ),
  );

  Future<void> _save(BuildContext context, String name, _Fetch fetch) async {
    context.showAppMessage('Скачиваем «$name»…');
    try {
      final content = await fetch();
      if (context.mounted) await saveFile(context, env.device, content);
    } catch (e) {
      if (context.mounted) context.showAppMessage(userErrorText(e));
    }
  }

  Future<void> _upload(BuildContext context, DossierSlot slot) async {
    final cubit = context.read<HrCardCubit>();
    final picked = await pickLocalFiles(
      context,
      env.device,
      problem: dossierProblem,
      title: slot.title,
      several: true,
      extensions: dossierExtensions,
    );
    if (picked.files.isEmpty) {
      if (picked.error case final error? when context.mounted) {
        context.showAppMessage(error);
      }
      return;
    }
    final error = await cubit.upload(slot, picked.files) ?? picked.error;
    if (context.mounted) {
      context.showAppMessage(
        error ??
            (picked.files.length == 1
                ? 'Документ загружен'
                : 'Документы загружены'),
      );
    }
  }

  Future<void> _delete(BuildContext context, PersonnelFile file) async {
    final cubit = context.read<HrCardCubit>();
    final sure = await showAppConfirmSheet(
      context: context,
      title: 'Удалить документ?',
      message:
          'Файл «${file.name}» будет удалён из личного дела. Вернуть его '
          'нельзя.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!sure) return;
    final error = await cubit.delete(file);
    if (context.mounted) context.showAppMessage(error ?? 'Документ удалён');
  }

  Future<void> _menu(BuildContext context, PersonnelFile file) async {
    final action = await showAppActionSheet<_Do>(
      context: context,
      title: file.name,
      caption: 'Документ',
      icon: Icons.description_outlined,
      actions: [
        const AppSheetActionItem(
          value: _Do.open,
          icon: Icons.visibility_outlined,
          label: 'Открыть',
        ),
        const AppSheetActionItem(
          value: _Do.save,
          icon: Icons.download_rounded,
          label: 'Скачать',
        ),
        if (isPersonnelImage(file) && !file.primary)
          const AppSheetActionItem(
            value: _Do.photo,
            icon: Icons.account_circle_outlined,
            label: 'Сделать главным фото',
          ),
        const AppSheetActionItem(
          value: _Do.delete,
          icon: Icons.delete_outline_rounded,
          label: 'Удалить',
          danger: true,
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    Future<HrContent> fetch() => env.repository.content(file);
    switch (action) {
      case _Do.open:
        await _open(context, file.name, file.size, fetch);
      case _Do.save:
        await _save(context, file.name, fetch);
      case _Do.photo:
        await cropHrPhoto(context, () async => (await fetch()).bytes);
      case _Do.delete:
        await _delete(context, file);
    }
  }

  @override
  Widget build(BuildContext context) {
    final errors = state.errors;
    final reload = context.read<HrCardCubit>().load;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppHint('Всего документов: ${state.documentCount}'),
        const SizedBox(height: 6),
        const AppSectionTitle('Кадровое досье'),
        if (errors[HrPart.files] case final error?)
          AppErrorBanner(error, onRetry: reload),
        for (final slot in DossierSlot.values) _slot(context, slot),
        const SizedBox(height: 14),
        const AppSectionTitle('Заявления на отпуск'),
        if (errors[HrPart.requests] case final error?)
          AppErrorBanner(error, onRetry: reload)
        else if (state.requests.isEmpty)
          const AppHint('Заявок пока нет'),
        for (final request in state.requests) _request(context, request),
        const SizedBox(height: 20),
        const AppSectionTitle('Документы оснований'),
        if (errors[HrPart.schedule] ?? errors[HrPart.basis] case final error?)
          AppErrorBanner(error, onRetry: reload)
        else if (state.basis.isEmpty)
          const AppHint('Прикреплённых файлов нет'),
        for (final document in state.basis) _basis(context, document),
      ],
    );
  }

  Widget _slot(BuildContext context, DossierSlot slot) {
    final scheme = Theme.of(context).colorScheme;
    final files = [
      for (final file in state.files)
        if (file.slot == slot.id) file,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slot.title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    AppHint(slot.hint),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AppToolButton(
                icon: Icons.upload_rounded,
                tooltip: 'Загрузить: ${slot.title}',
                busy: state.busy.contains(slot.id),
                onPressed: () => _upload(context, slot),
              ),
            ],
          ),
          for (final file in files)
            FileRow(
              leading: FileBadge(kind: fileKindOf(file.name)),
              title: file.name,
              subtitle: joinFacts([
                fileSizeLabel(file.size),
                if (DateTime.tryParse(file.created) case final created?)
                  hrDate(created),
              ]),
              tags: [
                if (file.primary)
                  AppTag(label: 'Главное фото', color: scheme.primary),
              ],
              onTap: () => _open(
                context,
                file.name,
                file.size,
                () => env.repository.content(file),
              ),
              trailing: state.busy.contains(file.id)
                  ? const SizedBox.square(
                      dimension: 40,
                      child: Center(
                        child: SizedBox.square(
                          dimension: 18,
                          child: AppSpinner(strokeWidth: 2),
                        ),
                      ),
                    )
                  : IconButton(
                      tooltip: 'Действия: ${file.name}',
                      onPressed: () => _menu(context, file),
                      icon: const AppIcon(Icons.more_vert_rounded, size: 20),
                    ),
            ),
        ],
      ),
    );
  }

  Widget _request(BuildContext context, LeaveRequest request) => FileRow(
    leading: const FileBadge(kind: FileKind.pdf),
    title:
        '${leaveKindLabel(request.kind, request.kindCode)} · '
        '${daysWord(request.daysCount)}',
    subtitle:
        '${formatVacationRange(request.dateFrom, request.dateTo)} · '
        '${leaveStatusLabel(request)}',
    onTap: () => _open(
      context,
      'Заявление на отпуск ${request.id}.pdf',
      0,
      () => env.repository.leaveApplication(request),
    ),
    trailing: const _Chevron(),
  );

  Widget _basis(BuildContext context, BasisDocument document) => FileRow(
    leading: FileBadge(kind: fileKindOf(document.name)),
    title: document.name,
    subtitle: joinFacts([
      document.label,
      if (document.from.isNotEmpty && document.to.isNotEmpty)
        formatVacationRange(document.from, document.to),
      fileSizeLabel(document.size),
    ]),
    onTap: () => _open(
      context,
      document.name,
      document.size,
      () => env.repository.basisContent(document),
    ),
    trailing: const _Chevron(),
  );
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) => AppIcon(
    Icons.chevron_right_rounded,
    size: 20,
    color: Theme.of(
      context,
    ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
  );
}
