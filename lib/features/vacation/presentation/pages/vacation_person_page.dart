import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/files/file_device.dart';
import '../../../../core/files/file_view.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/vacation_schedule_models.dart';
import '../../domain/utils/vacation_logic.dart';
import '../../domain/utils/vacation_staff.dart';
import '../bloc/vacation_person_cubit.dart';
import '../vacation_env.dart';
import '../vacation_ui.dart';
import '../widgets/leave_request_sheet.dart';
import '../widgets/person_passes.dart';

const _signedLimit = 25 * 1024 * 1024;

Future<bool> openVacationPerson(
  BuildContext context,
  VacationEnv env,
  SchedulePerson person, {
  required int year,
}) async {
  final cubit = VacationPersonCubit(
    schedule: env.schedule,
    personId: person.id,
    year: year,
    attendance: env.attendance,
  )..load();
  await Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: VacationPersonPage(env: env, name: person.name),
      ),
    ),
  );
  final changed = cubit.state.changed;
  await cubit.close();
  return changed;
}

class VacationPersonPage extends StatelessWidget {
  const VacationPersonPage({super.key, required this.env, required this.name});

  final VacationEnv env;
  final String name;

  Future<void> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required Future<void> Function() action,
    String label = 'Удалить',
    bool danger = true,
  }) async {
    final confirmed = await showAppConfirmSheet(
      context: context,
      title: title,
      message: message,
      confirmLabel: label,
      icon: danger ? Icons.delete_outline_rounded : Icons.upload_file_rounded,
      danger: danger,
    );
    if (confirmed) await action();
  }

  Future<void> _link(BuildContext context, VacationPersonCubit cubit) async {
    final List<StaffOption> options;
    try {
      options = await env.schedule.linkOptions();
    } catch (error) {
      if (context.mounted) context.showAppMessage(userErrorText(error));
      return;
    }
    if (!context.mounted) return;
    final user = await showAppSearchSheet<StaffOption>(
      context: context,
      title: 'Пользователь системы',
      icon: Icons.link_rounded,
      searchHint: 'Имя или почта',
      emptyText: 'Никого не нашли',
      search: (query) => [
        for (final option in options)
          if (matchesStaffQuery(query, [option.name, option.email])) option,
      ],
      itemBuilder: (context, option, onTap) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: VacationAvatar(name: option.name),
        title: Text(option.name),
        subtitle: option.email == null ? null : AppHint(option.email!),
        onTap: onTap,
      ),
    );
    if (user != null) await cubit.link(user);
  }

  Future<void> _upload(
    BuildContext context,
    VacationPersonCubit cubit,
    LeaveDocument document,
  ) async {
    final List<LocalFile> picked;
    try {
      picked = await env.device.pick(FileSource.file, extensions: ['pdf']);
    } catch (_) {
      if (context.mounted) context.showAppMessage('Не удалось выбрать файл');
      return;
    }
    if (picked.isEmpty || !context.mounted) return;
    final file = picked.first;
    if (!isPdfName(file.name)) {
      context.showAppMessage('Нужен файл в формате PDF');
      return;
    }
    if (file.size > _signedLimit) {
      context.showAppMessage('Файл больше 25 МБ');
      return;
    }
    await _confirm(
      context,
      title: document.signed
          ? 'Заменить подписанное заявление?'
          : 'Загрузить подписанное заявление?',
      message: document.signed
          ? 'Текущий подписанный файл будет заменён на «${file.name}».'
          : 'Файл «${file.name}» заменит сформированное заявление. '
                'Неподписанный PDF будет удалён из системы.',
      label: document.signed ? 'Заменить' : 'Загрузить',
      danger: false,
      action: () =>
          cubit.uploadSigned(document, path: file.path, name: file.name),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(name)),
    body: BlocConsumer<VacationPersonCubit, VacationPersonState>(
      listenWhen: (before, after) =>
          after.message != null && before.message != after.message,
      listener: (context, state) {
        context.showAppMessage(state.message!.text);
        if (state.removed) Navigator.of(context).pop();
      },
      builder: (context, state) {
        final cubit = context.read<VacationPersonCubit>();
        final card = state.card;
        return ResponsivePageBody(
          edgeToEdge: true,
          child: Builder(
            builder: (context) => RefreshIndicator.adaptive(
              onRefresh: cubit.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: PageInsets.list(context),
                children: [
                  if (state.busy) const LinearProgressIndicator(minHeight: 2),
                  if (state.error != null)
                    AppErrorBanner(state.error!, onRetry: cubit.load),
                  if (card == null) ...[
                    if (state.loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: AppSpinner()),
                      ),
                  ] else
                    AbsorbPointer(
                      absorbing: state.busy,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _content(context, cubit, state, card),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  List<Widget> _content(
    BuildContext context,
    VacationPersonCubit cubit,
    VacationPersonState state,
    PersonSchedule card,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final person = card.person;
    final totals = <AbsenceKey, int>{};
    for (final day in card.days) {
      totals.update(
        absenceKeyOf(day.kind, day.kindCode),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final kinds = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      VacationSectionTitle('Отсутствия за ${cubit.year} год'),
      VacationCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              card.days.isEmpty
                  ? 'Отмеченных дней нет'
                  : 'Всего ${daysWord(card.days.length)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            for (final MapEntry(:key, :value) in kinds) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  AppIcon(
                    absenceIcon(key),
                    size: 18,
                    color: context.readableInk(absenceColor(key)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(absenceKeyLabel(key))),
                  Text(daysWord(value)),
                ],
              ),
            ],
            if (person.note != null) ...[
              const SizedBox(height: 8),
              AppHint('Период: ${person.note}'),
            ],
          ],
        ),
      ),
      const VacationSectionTitle('Опоздания и проходы'),
      PersonPassesCard(state: state, onRetry: cubit.loadPasses),
      const VacationSectionTitle('Пользователь системы'),
      VacationCard(
        onTap: () => _link(context, cubit),
        padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
        child: Row(
          children: [
            AppIcon(Icons.link_rounded, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.authUserId == null
                        ? 'Не привязан'
                        : person.email ?? 'Пользователь #${person.authUserId}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  AppHint(
                    person.authUserId == null
                        ? 'Нажмите, чтобы выбрать пользователя'
                        : 'Нажмите, чтобы выбрать другого',
                  ),
                ],
              ),
            ),
            if (person.authUserId == null)
              const SizedBox(height: 48)
            else
              IconButton(
                tooltip: 'Убрать связь',
                onPressed: () => _confirm(
                  context,
                  title: 'Убрать связь с пользователем?',
                  message:
                      'Строка графика останется, но не будет связана с учётной '
                      'записью.',
                  label: 'Убрать',
                  action: () => cubit.link(null),
                ),
                icon: const AppIcon(Icons.link_off_rounded),
              ),
          ],
        ),
      ),
      if (card.documents.isNotEmpty) ...[
        const VacationSectionTitle('Заявления'),
        for (final document in card.documents)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _DocumentCard(
              document: document,
              onOpen: () => openVacationFile(
                context,
                env,
                leaveDocumentFileName(document),
                () => env.schedule.application(person.id, document.requestId),
              ),
              onUpload: () => _upload(context, cubit, document),
            ),
          ),
      ],
      const VacationSectionTitle('Ручные записи и основания'),
      if (state.entriesError != null)
        AppErrorBanner(state.entriesError!, onRetry: cubit.load)
      else if (state.entries.isEmpty)
        const AppHint('Ручных записей за этот год нет'),
      for (final entry in state.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _EntryCard(
            entry: entry,
            onOpen: (file) => openVacationFile(
              context,
              env,
              file.name,
              () => env.schedule.entryFile(entry.id, file.id),
            ),
            onRemoveFile: (file) => _confirm(
              context,
              title: 'Удалить документ?',
              message:
                  '«${file.name}» будет удалён из записи. Последний документ '
                  'удалить нельзя, если основание обязательно.',
              action: () => cubit.removeFile(entry, file),
            ),
            onRemove: () => _confirm(
              context,
              title: 'Удалить ручную запись?',
              message:
                  'Запись, её документы и связанные дни графика будут удалены.',
              action: () => cubit.removeEntry(entry),
            ),
          ),
        ),
      if (card.days.isNotEmpty) ...[
        const VacationSectionTitle('Дни отсутствий'),
        VacationCard(
          padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
          child: Column(
            children: [
              for (final day in card.days)
                Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(formatVacationDate(day.date, withYear: false)),
                            AppHint(
                              absenceKeyLabel(
                                absenceKeyOf(day.kind, day.kindCode),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (day.id case final id?)
                      IconButton(
                        tooltip:
                            'Удалить ${formatVacationDate(day.date, withYear: false)}',
                        onPressed: () => _confirm(
                          context,
                          title: 'Удалить день из графика?',
                          message:
                              '${formatVacationDate(day.date)} больше не будет '
                              'отмечен как отсутствие.',
                          action: () => cubit.removeDay(id),
                        ),
                        icon: AppIcon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: scheme.error,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),
      TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: scheme.error,
          minimumSize: const Size.fromHeight(46),
        ),
        onPressed: () => _confirm(
          context,
          title: 'Удалить сотрудника из графика?',
          message:
              'Все отмеченные дни отсутствий этого сотрудника за год будут '
              'удалены.',
          action: cubit.removePerson,
        ),
        icon: const AppIcon(Icons.delete_outline_rounded),
        label: const Text('Удалить из графика'),
      ),
    ];
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.document,
    required this.onOpen,
    required this.onUpload,
  });

  final LeaveDocument document;
  final Future<void> Function() onOpen;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) => VacationCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          leaveKindLabel(document.kind, 0),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        AppHint(formatVacationRange(document.from, document.to)),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: AppTag(
            label: document.signed ? 'Подписано' : 'Не подписано',
            color: toneColor(
              document.signed ? LeaveTone.positive : LeaveTone.pending,
            ),
          ),
        ),
        if (document.signed && document.signedBy != null) ...[
          const SizedBox(height: 4),
          AppHint('Загрузил(а): ${document.signedBy}'),
        ],
        const SizedBox(height: 10),
        LoadFileButton(
          label: 'Открыть PDF',
          icon: Icons.picture_as_pdf_outlined,
          open: onOpen,
        ),
        TextButton.icon(
          onPressed: onUpload,
          icon: const AppIcon(Icons.upload_file_rounded),
          label: Text(
            document.signed ? 'Заменить подписанный' : 'Загрузить подписанный',
          ),
        ),
      ],
    ),
  );
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.onOpen,
    required this.onRemoveFile,
    required this.onRemove,
  });

  final ManualEntry entry;
  final Future<void> Function(EntryFile file) onOpen;
  final ValueChanged<EntryFile> onRemoveFile;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => VacationCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(entry.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        if (entry.from.isNotEmpty && entry.to.isNotEmpty)
          AppHint(formatVacationRange(entry.from, entry.to)),
        if (entry.reason != null) ...[
          const SizedBox(height: 6),
          Text(entry.reason!),
        ],
        if (entry.author != null) ...[
          const SizedBox(height: 4),
          AppHint('Внёс(ла): ${entry.author}'),
        ],
        const SizedBox(height: 8),
        if (entry.files.isEmpty) const AppHint('Документов нет'),
        for (final file in entry.files)
          Row(
            children: [
              Expanded(
                child: LoadFileButton(
                  label: file.name,
                  icon: Icons.insert_drive_file_outlined,
                  open: () => onOpen(file),
                ),
              ),
              IconButton(
                tooltip: 'Удалить ${file.name}',
                onPressed: () => onRemoveFile(file),
                icon: const AppIcon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: onRemove,
          child: const Text('Удалить запись'),
        ),
      ],
    ),
  );
}
