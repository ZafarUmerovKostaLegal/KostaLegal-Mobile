import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../domain/entities/tt_duplicates.dart';
import '../../domain/repositories/tt_projects_repository.dart';
import '../../domain/tt_report_period.dart';
import '../bloc/tt_duplicates_cubit.dart';
import '../bloc/tt_project_cubit.dart';
import '../tt_report_ui.dart';
import 'project_detail_page.dart';

class ProjectDuplicatesPage extends StatelessWidget {
  const ProjectDuplicatesPage({
    super.key,
    required this.repository,
    required this.project,
    this.from,
    this.to,
    this.now = DateTime.now,
  });

  final TtProjectsRepository repository;
  final ProjectRef project;
  final String? from;
  final String? to;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => TtDuplicatesCubit(repository, project, switch ((from, to)) {
      (final from?, final to?) => ProjectPeriod(from, to),
      _ => ProjectPeriod.of(PeriodSpan.month, now()),
    })..load(),
    child: _DuplicatesView(now),
  );
}

class _DuplicatesView extends StatelessWidget {
  const _DuplicatesView(this.now);

  final DateTime Function() now;

  Future<void> _pickPeriod(BuildContext context, ProjectPeriod period) async {
    final cubit = context.read<TtDuplicatesCubit>();
    final span = await showAppActionSheet<PeriodSpan>(
      context: context,
      icon: Icons.date_range_outlined,
      title: 'Период',
      actions: [
        for (final span in PeriodSpan.values)
          AppSheetActionItem(
            value: span,
            icon: Icons.calendar_today_outlined,
            label: periodLabel(span),
            selected: span == period.span,
          ),
      ],
    );
    if (span != null && context.mounted) {
      await cubit.setPeriod(ProjectPeriod.of(span, now()));
    }
  }

  Future<void> _archive(BuildContext context, int count) async {
    final cubit = context.read<TtDuplicatesCubit>();
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.archive_outlined,
      title: 'Архивировать дубликаты?',
      message:
          '${ttPlural(count, 'запись уйдёт', 'записи уйдут', 'записей уйдут')} '
          'из учёта времени в архив. В каждой группе останется минимум '
          'одна запись. Из архива запись можно вернуть.',
      confirmLabel: 'В архив',
      danger: true,
    );
    if (ok && context.mounted) await cubit.archive();
  }

  Future<void> _restore(BuildContext context, ArchivedEntry entry) async {
    final cubit = context.read<TtDuplicatesCubit>();
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.unarchive_outlined,
      title: 'Восстановить запись?',
      message: 'Запись снова появится в учёте времени.',
      confirmLabel: 'Восстановить',
    );
    if (ok && context.mounted) await cubit.restore(entry);
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<TtDuplicatesCubit, TtDuplicatesState>(
        listenWhen: (a, b) => a.messageId != b.messageId,
        listener: (context, state) => context.showAppMessage(state.message!),
        builder: (context, state) => Scaffold(
          body: ResponsivePageBody(
            edgeToEdge: true,
            child: Column(
              children: [
                ProgressSlot(
                  active: state.busy || (state.loading && _hasContent(state)),
                ),
                Expanded(
                  child: RefreshIndicator.adaptive(
                    onRefresh: context.read<TtDuplicatesCubit>().load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: PageInsets.list(context),
                      children: _content(context, state),
                    ),
                  ),
                ),
                if (state.groups.isNotEmpty) _footer(context, state),
              ],
            ),
          ),
        ),
      );

  bool _hasContent(TtDuplicatesState state) =>
      state.groups.isNotEmpty || state.archived.isNotEmpty;

  List<Widget> _content(BuildContext context, TtDuplicatesState state) {
    final cubit = context.read<TtDuplicatesCubit>();
    return [
      const AppHint(
        'Дубликаты: записи одного сотрудника с одинаковыми днём, задачей, '
        'заметкой, часами и суммой. Отмечены все повторы, кроме самой '
        'ранней записи.',
      ),
      const SizedBox(height: 10),
      AppPickerField(
        value: ttPeriodLabel(state.period.from, state.period.to),
        placeholder: '',
        icon: Icons.date_range_outlined,
        onTap: () => _pickPeriod(context, state.period),
      ),
      const SizedBox(height: 12),
      if (state.error case final error?)
        AppErrorBanner(error, onRetry: cubit.load)
      else if (state.loading && !_hasContent(state))
        const TtLoadingBlock()
      else ...[
        if (state.groups.isEmpty && !state.loading)
          const AppEmptyState(
            icon: Icons.task_alt_rounded,
            title: 'Дубликаты не найдены',
            text: 'За этот период повторов в проекте нет',
          )
        else if (state.groups.isNotEmpty) ...[
          Text(
            [
              ttPlural(state.groups.length, 'группа', 'группы', 'групп'),
              ttPlural(state.entryCount, 'запись', 'записи', 'записей'),
              ttPlural(
                state.userCount,
                'сотрудник',
                'сотрудника',
                'сотрудников',
              ),
            ].join(' · '),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          Wrap(
            spacing: 4,
            children: [
              TextButton(
                onPressed: state.busy ? null : cubit.pickRepeats,
                child: const Text('Отметить повторы'),
              ),
              TextButton(
                onPressed: state.busy ? null : cubit.clearPicked,
                child: const Text('Снять отметки'),
              ),
            ],
          ),
          for (final group in state.groups)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _GroupCard(group, state.picked),
            ),
        ],
        if (state.archived.isNotEmpty) ...[
          const SizedBox(height: 8),
          const AppSectionTitle('Архив'),
          for (final entry in state.archived)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ArchivedCard(
                entry,
                onRestore: state.busy ? null : () => _restore(context, entry),
              ),
            ),
        ],
      ],
    ];
  }

  Widget _footer(BuildContext context, TtDuplicatesState state) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: state.busy || state.loading || state.picked.isEmpty
              ? null
              : () => _archive(context, state.picked.length),
          style: appButtonStyle,
          child: Text(
            state.picked.isEmpty
                ? 'Отметьте записи для архива'
                : 'В архив: ${state.picked.length}',
          ),
        ),
      ),
    ),
  );
}

const _strong = TextStyle(
  fontSize: 14,
  height: 1.3,
  fontWeight: FontWeight.w700,
);

class _GroupCard extends StatelessWidget {
  const _GroupCard(this.group, this.picked);

  final DuplicateGroup group;
  final Set<String> picked;

  @override
  Widget build(BuildContext context) => TtReportSurface(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(group.userName, style: _strong),
        AppHint(
          [
            ttFormatShortIso(group.workDate, withYear: true),
            if (group.taskName.isNotEmpty) group.taskName,
          ].join(' · '),
        ),
        const SizedBox(height: 4),
        for (final entry in group.entries) ...[
          const Divider(height: 1),
          _row(context, entry),
        ],
      ],
    ),
  );

  Widget _row(BuildContext context, DuplicateEntry entry) {
    final marked = picked.contains(entry.key);
    final toggle = context.read<TtDuplicatesCubit>().toggle;
    return InkWell(
      onTap: () => toggle(group, entry),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox.adaptive(
              value: marked,
              onChanged: (_) => toggle(group, entry),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.note.isEmpty ? 'Без заметки' : entry.note,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, height: 1.35),
                  ),
                  const SizedBox(height: 3),
                  AppHint(
                    [
                      ttFormatHours(entry.hours),
                      if (entry.amount != 0)
                        ttFormatMoney(entry.amount, entry.currency),
                      if (ttMomentLabel(entry.createdAt) case final at
                          when at.isNotEmpty)
                        'создана $at',
                    ].join(' · '),
                  ),
                  const SizedBox(height: 5),
                  AppTag(
                    label: marked ? 'В архив' : 'Останется',
                    color: marked ? ttReportAmber : ttReportGreen,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArchivedCard extends StatelessWidget {
  const _ArchivedCard(this.entry, {required this.onRestore});

  final ArchivedEntry entry;
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) => TtReportSurface(
    padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.userName.isEmpty ? 'Сотрудник' : entry.userName,
                style: _strong,
              ),
              AppHint(
                [
                  ttFormatShortIso(entry.workDate, withYear: true),
                  if (entry.hours > 0) ttFormatHours(entry.hours),
                  if (entry.taskName.isNotEmpty) entry.taskName,
                ].join(' · '),
              ),
              if (entry.note.isNotEmpty)
                Text(
                  entry.note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, height: 1.35),
                ),
              if (ttMomentLabel(entry.archivedAt) case final at
                  when at.isNotEmpty)
                AppHint('В архиве с $at'),
            ],
          ),
        ),
        AppToolButton(
          icon: Icons.unarchive_outlined,
          tooltip: 'Восстановить',
          onPressed: onRestore ?? () {},
          busy: onRestore == null,
        ),
      ],
    ),
  );
}
