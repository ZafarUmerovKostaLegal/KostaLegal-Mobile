import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/entities/tt_report_filters.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/tt_report_logic.dart';
import '../../domain/tt_report_period.dart';
import '../../domain/tt_review_history.dart';
import '../bloc/tt_confirmations_cubit.dart';
import '../tt_report_ui.dart';
import 'tt_confirmation_card.dart';
import 'tt_report_comments_sheet.dart';
import 'tt_review_history_sheet.dart';

enum _CardAction {
  open,
  sign,
  priority,
  partners,
  comments,
  history,
  invoice,
  export,
  delete,
}

class TtReportConfirmationsView extends StatefulWidget {
  const TtReportConfirmationsView({
    super.key,
    required this.cubit,
    required this.people,
    required this.sections,
    required this.onPreview,
    this.onInvoice,
    this.save = saveTtReportFile,
  });

  final TtConfirmationsCubit cubit;
  final TtPeople people;
  final Widget sections;
  final ValueChanged<TtReportPreviewArgs> onPreview;
  final ValueChanged<TtPartnerConfirmation>? onInvoice;
  final TtReportFileSaver save;

  @override
  State<TtReportConfirmationsView> createState() =>
      _TtReportConfirmationsViewState();
}

class _TtReportConfirmationsViewState extends State<TtReportConfirmationsView> {
  late final _search = TextEditingController(text: _cubit.state.search);
  final _opened = <String>{};

  TtConfirmationsCubit get _cubit => widget.cubit;
  TtPeople get _people => widget.people;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _sign(
    TtPendingReportsCubit cubit,
    TtPartnerConfirmation item,
  ) async {
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.draw_outlined,
      caption: 'Согласование',
      title: 'Подписать отчёт?',
      message:
          '${item.displayTitle}\n${ttPeriodLabel(item.dateFrom, item.dateTo)}',
      confirmLabel: 'Подписать',
    );
    if (ok) await cubit.sign(item);
  }

  Future<void> _priority(
    TtPendingReportsCubit cubit,
    TtPartnerConfirmation item,
  ) async {
    final next = await showAppActionSheet<TtReviewPriority>(
      context: context,
      icon: Icons.flag_outlined,
      caption: item.displayTitle,
      title: 'Приоритет проверки',
      actions: [
        for (final p in TtReviewPriority.values)
          AppSheetActionItem(
            value: p,
            icon: Icons.flag_rounded,
            label: p.label,
            selected: p == item.priority,
          ),
      ],
    );
    if (next != null) await cubit.changePriority(item, next);
  }

  Future<void> _delete(TtPartnerConfirmation item) async {
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.delete_outline_rounded,
      title: 'Удалить сформированный отчёт?',
      message:
          'Отчёт «${item.displayTitle}» будет снят с проверки партнёров. '
          'Записи времени не удаляются.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (ok) await _cubit.delete(item);
  }

  Future<void> _comments(TtPartnerConfirmation item) => showTtReportComments(
    context,
    item: item,
    reports: _cubit.reports,
    people: _people,
    viewerId: _cubit.user?.id,
    onChanged: (comments) => _cubit.commentsChanged(item.id, comments),
  );

  Future<void> _partners(TtPartnerConfirmation item) async {
    final cubit = _cubit;
    final id = await showAppSheet<int>(
      context: context,
      builder: (ctx) => _PartnersSheet(
        item: item,
        people: _people,
        canRevoke: (id) =>
            cubit is TtConfirmedReportsCubit &&
            canRevokeSignature(item, id, cubit.user),
      ),
    );
    if (id == null || !mounted || cubit is! TtConfirmedReportsCubit) return;
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.undo_rounded,
      title: 'Отозвать подпись?',
      message:
          'Подпись партнёра ${_people.name(id)} будет снята, '
          'и отчёт вернётся на проверку.',
      confirmLabel: 'Отозвать',
      danger: true,
    );
    if (ok) await cubit.revoke(item, id);
  }

  Future<void> _menu(TtPartnerConfirmation item) async {
    final cubit = _cubit;
    final user = cubit.user;
    final manages = canManageConfirmation(item, user);
    final action = await showAppActionSheet<_CardAction>(
      context: context,
      icon: Icons.description_outlined,
      caption: ttPeriodLabel(item.dateFrom, item.dateTo),
      title: item.displayTitle,
      actions: [
        const AppSheetActionItem(
          value: _CardAction.open,
          icon: Icons.visibility_outlined,
          label: 'Открыть отчёт',
        ),
        if (cubit is TtPendingReportsCubit && canSignConfirmation(item, user))
          const AppSheetActionItem(
            value: _CardAction.sign,
            icon: Icons.draw_outlined,
            label: 'Подписать',
            emphasize: true,
          ),
        if (cubit is TtPendingReportsCubit && manages)
          AppSheetActionItem(
            value: _CardAction.priority,
            icon: Icons.flag_outlined,
            label: 'Приоритет',
            hint: item.priority.label,
          ),
        AppSheetActionItem(
          value: _CardAction.partners,
          icon: Icons.verified_user_outlined,
          label: 'Партнёры и подписи',
          hint:
              'Подписали ${item.signatures.length} из ${item.partnerIds.length}',
        ),
        AppSheetActionItem(
          value: _CardAction.comments,
          icon: Icons.chat_bubble_outline_rounded,
          label: 'Комментарии',
          hint: item.commentsCount == 0 ? null : '${item.commentsCount}',
        ),
        const AppSheetActionItem(
          value: _CardAction.history,
          icon: Icons.history_rounded,
          label: 'История проверки',
        ),
        if (widget.onInvoice != null)
          AppSheetActionItem(
            value: _CardAction.invoice,
            icon: Icons.receipt_long_outlined,
            label: item.invoiceId.isEmpty ? 'Создать счёт' : 'Открыть счёт',
            hint: item.invoiceId.isEmpty ? 'По записям этого отчёта' : null,
          ),
        const AppSheetActionItem(
          value: _CardAction.export,
          icon: Icons.table_chart_outlined,
          label: 'Скачать Excel',
        ),
        if (manages)
          AppSheetActionItem(
            value: _CardAction.delete,
            icon: Icons.delete_outline_rounded,
            label: 'Удалить отчёт',
            hint: item.invoiceId.isEmpty ? null : 'По отчёту выставлен счёт',
            enabled: item.invoiceId.isEmpty,
            danger: true,
            separated: true,
          ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _CardAction.open:
        widget.onPreview(TtReportPreviewArgs.ofConfirmation(item));
      case _CardAction.sign:
        if (cubit is TtPendingReportsCubit) await _sign(cubit, item);
      case _CardAction.priority:
        if (cubit is TtPendingReportsCubit) await _priority(cubit, item);
      case _CardAction.partners:
        await _partners(item);
      case _CardAction.comments:
        await _comments(item);
      case _CardAction.history:
        await showTtReviewHistory(
          context,
          item: item,
          reports: cubit.reports,
          people: _people,
        );
      case _CardAction.invoice:
        widget.onInvoice?.call(item);
      case _CardAction.export:
        await exportTtReport(context, cubit.export(item), widget.save);
      case _CardAction.delete:
        await _delete(item);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<TtConfirmationsState>(
    stream: _cubit.stream,
    initialData: _cubit.state,
    builder: (context, _) => Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ttReportGutter,
            4,
            ttReportGutter,
            8,
          ),
          child: Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: _search,
                  hint: 'Проект, клиент, период',
                  onChanged: _cubit.search,
                ),
              ),
              const SizedBox(width: 8),
              widget.sections,
            ],
          ),
        ),
        Expanded(child: _content(_cubit.state)),
      ],
    ),
  );

  Widget _content(TtConfirmationsState state) {
    final cubit = _cubit;
    final items = state.visible;
    final hasItems = state.items.isNotEmpty;
    final ready = state.error == null && (state.loaded || hasItems);
    final shown = ready && (hasItems || !state.loading)
        ? items
        : const <TtPartnerConfirmation>[];
    final more = shown.isNotEmpty && state.hasMore;
    final rows = state.archive
        ? _archiveRows(shown, expanded: state.search.trim().isNotEmpty)
        : shown;
    return RefreshIndicator.adaptive(
      onRefresh: cubit.load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          12,
          0,
          12,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: 1 + rows.length + (more ? 1 : 0),
        itemBuilder: (_, i) {
          if (i == 0) return _header(state, shown.length);
          if (i > rows.length) {
            return TtMoreButton(
              busy: state.loadingMore,
              onPressed: () {
                if (cubit is TtPendingReportsCubit) cubit.loadMore();
              },
            );
          }
          final row = rows[i - 1];
          if (row is int) return AppSectionTitle('$row');
          if (row is TtArchiveMonth) return _month(row);
          final item = row as TtPartnerConfirmation;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TtConfirmationCard(
              key: ValueKey(item.id),
              item: item,
              people: _people,
              stage: ttReviewStage(item, cubit.user),
              busy: state.busy.contains(item.id),
              onOpen: () =>
                  widget.onPreview(TtReportPreviewArgs.ofConfirmation(item)),
              onMenu: () => _menu(item),
              onComments: () => _comments(item),
              onPartners: () => _partners(item),
              onPriority:
                  cubit is TtPendingReportsCubit &&
                      canManageConfirmation(item, cubit.user)
                  ? () => _priority(cubit, item)
                  : null,
              onSign:
                  cubit is TtPendingReportsCubit &&
                      canSignConfirmation(item, cubit.user)
                  ? () => _sign(cubit, item)
                  : null,
            ),
          );
        },
      ),
    );
  }

  List<Object> _archiveRows(
    List<TtPartnerConfirmation> items, {
    required bool expanded,
  }) {
    final rows = <Object>[];
    int? year;
    for (final month in ttArchiveByMonth(items)) {
      if (month.year != year) rows.add(year = month.year);
      rows.add(month);
      if (expanded || _opened.contains(month.key)) rows.addAll(month.items);
    }
    return rows;
  }

  Widget _month(TtArchiveMonth month) {
    final expanded =
        _opened.contains(month.key) || _cubit.state.search.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        expanded: expanded,
        child: TtReportSurface(
          onTap: () => setState(() {
            if (!_opened.remove(month.key)) _opened.add(month.key);
          }),
          child: Row(
            children: [
              AppIcon(
                Icons.folder_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  ttMonthName(month.month),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AppHint(
                ttPlural(month.items.length, 'отчёт', 'отчёта', 'отчётов'),
              ),
              const SizedBox(width: 8),
              AppIcon(
                expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(TtConfirmationsState state, int shown) {
    final cubit = _cubit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cubit is TtPendingReportsCubit)
          _PendingFilters(cubit: cubit, state: state)
        else if (cubit is TtConfirmedReportsCubit)
          _ConfirmedFilters(cubit: cubit, state: state, people: _people),
        const SizedBox(height: 10),
        if (state.loading && state.items.isEmpty)
          const TtLoadingBlock()
        else if (state.error != null)
          TtReportFailure(text: state.error!, onRetry: cubit.load)
        else if (shown == 0)
          AppEmptyState(
            icon: Icons.fact_check_outlined,
            title: state.items.isNotEmpty
                ? 'Ничего не найдено'
                : cubit is TtPendingReportsCubit
                ? 'Нет отчётов на проверке'
                : 'Нет подтверждённых отчётов',
            text: state.items.isNotEmpty
                ? 'Измените запрос или фильтры'
                : cubit is TtPendingReportsCubit && !state.allScope
                ? 'Здесь появятся отчёты, где нужна ваша подпись'
                : null,
          ),
      ],
    );
  }
}

class _PendingFilters extends StatelessWidget {
  const _PendingFilters({required this.cubit, required this.state});

  final TtPendingReportsCubit cubit;
  final TtConfirmationsState state;

  @override
  Widget build(BuildContext context) => TtChipStrip(
    bleed: ttReportGutter,
    children: [
      if (cubit.canViewAll)
        TtPill(
          label: state.allScope ? 'Все отчёты' : 'Мои отчёты',
          selected: false,
          onTap: () => cubit.setScope(all: !state.allScope),
          dot: Theme.of(context).colorScheme.primary,
        ),
      TtPill(
        label: 'Все',
        badge: state.counts?.all,
        selected: state.priority == null,
        onTap: () => cubit.filterPriority(null),
      ),
      for (final p in TtReviewPriority.values)
        TtPill(
          label: p.label,
          badge: state.counts?.of(p),
          dot: ttPriorityColor(p),
          selected: state.priority == p,
          onTap: () => cubit.filterPriority(p),
        ),
    ],
  );
}

class _ConfirmedFilters extends StatelessWidget {
  const _ConfirmedFilters({
    required this.cubit,
    required this.state,
    required this.people,
  });

  final TtConfirmedReportsCubit cubit;
  final TtConfirmationsState state;
  final TtPeople people;

  Future<void> _period(BuildContext context) async {
    final today = cubit.today;
    final picked = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 2, 12, 31),
      initialDateRange: DateTimeRange(
        start: ttParseIsoDate(state.from) ?? today,
        end: ttParseIsoDate(state.to) ?? today,
      ),
    );
    if (picked == null) return;
    await cubit.setPeriod(ttIsoDate(picked.start), ttIsoDate(picked.end));
  }

  Future<void> _partner(BuildContext context) async {
    final ids = {for (final item in state.items) ...item.partnerIds}.toList()
      ..sort((a, b) => people.name(a).compareTo(people.name(b)));
    final next = await showAppActionSheet<int>(
      context: context,
      icon: Icons.verified_user_outlined,
      caption: 'Подтверждённые',
      title: 'Партнёр',
      actions: [
        AppSheetActionItem(
          value: 0,
          icon: Icons.groups_outlined,
          label: 'Все партнёры',
          selected: state.partnerId == null,
        ),
        for (final id in ids)
          AppSheetActionItem(
            value: id,
            icon: Icons.person_outline_rounded,
            label: people.name(id),
            selected: state.partnerId == id,
          ),
      ],
    );
    if (next != null) cubit.filterPartner(next == 0 ? null : next);
  }

  @override
  Widget build(BuildContext context) {
    return TtChipStrip(
      bleed: ttReportGutter,
      children: [
        if (!state.archive)
          TtPill(
            label: ttPeriodLabel(state.from, state.to),
            selected: false,
            onTap: () => _period(context),
            dot: Theme.of(context).colorScheme.primary,
          ),
        if (!state.archive && !cubit.isDefaultPeriod)
          TtPill(
            label: 'С начала года',
            selected: false,
            onTap: cubit.resetPeriod,
          ),
        TtPill(
          label: state.partnerId == null
              ? 'Все партнёры'
              : people.name(state.partnerId!),
          selected: state.partnerId != null,
          onTap: () => _partner(context),
        ),
        TtPill(
          label: 'Архив по месяцам',
          selected: state.archive,
          onTap: () => cubit.showArchive(archive: !state.archive),
        ),
      ],
    );
  }
}

class _PartnersSheet extends StatelessWidget {
  const _PartnersSheet({
    required this.item,
    required this.people,
    required this.canRevoke,
  });

  final TtPartnerConfirmation item;
  final TtPeople people;
  final bool Function(int id) canRevoke;

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.verified_user_outlined,
      title: 'Партнёры и подписи',
      subtitle: item.displayTitle,
      onClose: () => Navigator.of(context).pop(),
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (item.partnerIds.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: AppHint('В проекте не назначены партнёры'),
          ),
        for (final id in item.partnerIds)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                TtSignerAvatar(
                  id: id,
                  people: people,
                  signed: item.signatureOf(id) != null,
                  size: 36,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        people.name(id),
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      AppHint(switch (item.signatureOf(id)) {
                        final signature? =>
                          'Подписал ${ttMomentLabel(signature.confirmedAt)}',
                        null => 'Ожидает подписи',
                      }),
                    ],
                  ),
                ),
                if (item.signatureOf(id) != null && canRevoke(id))
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(id),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    child: const Text('Отозвать'),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        if (item.submittedBy > 0)
          AppHint(
            'Отправил: ${people.name(item.submittedBy)}'
            '${item.createdAt.isEmpty ? '' : ', ${ttMomentLabel(item.createdAt)}'}',
          ),
        const SizedBox(height: 12),
      ],
    ),
  );
}
