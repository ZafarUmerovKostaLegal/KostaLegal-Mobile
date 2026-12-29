import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/tt_report_period.dart';
import '../bloc/tt_invoice_list_cubit.dart';
import '../tt_invoice_ui.dart';
import '../tt_report_ui.dart';

class TtInvoiceListView extends StatelessWidget {
  const TtInvoiceListView({
    super.key,
    required this.cubit,
    required this.sections,
    required this.onOpen,
    required this.onCreate,
    required this.onOpenReports,
  });

  final TtInvoiceListCubit cubit;
  final Widget sections;
  final ValueChanged<TtInvoice> onOpen;
  final VoidCallback onCreate;
  final VoidCallback? onOpenReports;

  Future<void> _delete(BuildContext context, TtInvoice invoice) async {
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.delete_outline_rounded,
      caption: invoice.title,
      title: 'Удалить черновик?',
      message:
          'Черновик будет удалён без возможности восстановления. '
          'Записи времени снова станут доступны для выставления.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (ok) await cubit.delete(invoice);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<TtInvoiceListCubit, TtInvoiceListState>(
        bloc: cubit,
        builder: (context, state) => Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ttReportGutter,
                    4,
                    ttReportGutter,
                    8,
                  ),
                  child: _Filters(
                    state: state,
                    sections: sections,
                    onChanged: cubit.apply,
                  ),
                ),
                Expanded(
                  child: RefreshIndicator.adaptive(
                    onRefresh: cubit.refresh,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        ttReportGutter,
                        4,
                        ttReportGutter,
                        76 + MediaQuery.paddingOf(context).bottom,
                      ),
                      children: [..._content(context, state)],
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              right: ttReportGutter,
              bottom: 12 + MediaQuery.paddingOf(context).bottom,
              child: AppFab(
                heroTag: null,
                onPressed: onCreate,
                tooltip: 'Новый счёт',
                child: const AppIcon(Icons.add_rounded),
              ),
            ),
          ],
        ),
      );

  List<Widget> _content(BuildContext context, TtInvoiceListState state) {
    if (state.loading) return const [TtLoadingBlock()];
    if (state.error case final error?) {
      return [TtReportFailure(text: error, onRetry: cubit.load)];
    }
    if (state.blocked) {
      return [
        AppEmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Счета по этому периоду недоступны',
          text:
              'Партнёры ещё не подписали отчёт по проекту за выбранные даты. '
              'Завершите подписание или измените фильтры.',
          action: onOpenReports == null
              ? null
              : FilledButton.tonal(
                  onPressed: onOpenReports,
                  style: appButtonStyle,
                  child: const Text('Открыть отчёты'),
                ),
        ),
      ];
    }
    if (state.items.isEmpty) {
      return [
        AppEmptyState(
          icon: Icons.receipt_long_outlined,
          title: state.filters.isEmpty
              ? 'Черновиков нет'
              : 'По фильтрам ничего не найдено',
          text: state.filters.isEmpty
              ? 'Создайте счёт из невыставленного времени и расходов. '
                    'Отправленные и оплаченные счета — в разделе «Реестр».'
              : 'Измените клиента, проект или даты.',
          action: state.filters.isEmpty
              ? null
              : OutlinedButton(
                  onPressed: () => cubit.apply(const TtInvoiceFilters()),
                  style: appButtonStyle,
                  child: const Text('Сбросить фильтры'),
                ),
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 8),
        child: AppHint(
          ttPlural(state.total, 'черновик', 'черновика', 'черновиков'),
        ),
      ),
      for (final invoice in state.items)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _InvoiceCard(
            invoice: invoice,
            client: state.directory.client(invoice.clientId)?.name ?? '',
            project: state.directory.project(invoice.projectId)?.name ?? '',
            busy: state.busy.contains(invoice.id),
            onTap: () => onOpen(invoice),
            onDelete: () => _delete(context, invoice),
          ),
        ),
      if (state.hasMore)
        TtMoreButton(busy: state.loadingMore, onPressed: cubit.loadMore),
    ];
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.state,
    required this.sections,
    required this.onChanged,
  });

  final TtInvoiceListState state;
  final Widget sections;
  final ValueChanged<TtInvoiceFilters> onChanged;

  Future<void> _dates(BuildContext context) async {
    final filters = state.filters;
    final today = DateTime.now();
    final range = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 2, 12, 31),
      helpText: 'Дата счёта',
      initialDateRange: filters.hasDates
          ? DateTimeRange(
              start: ttParseIsoDate(filters.dateFrom) ?? today,
              end: ttParseIsoDate(filters.dateTo) ?? today,
            )
          : null,
    );
    if (range == null) return;
    onChanged(filters.withDates(ttIsoDate(range.start), ttIsoDate(range.end)));
  }

  Future<void> _client(BuildContext context) async {
    final TtInvoiceListState(:filters, :directory) = state;
    final picked = await pickTtInvoiceClient(
      context,
      clients: directory.clients,
      selected: filters.clientId,
    );
    if (picked != null) onChanged(filters.withClient(picked.id));
  }

  Future<void> _project(BuildContext context) async {
    final TtInvoiceListState(:filters, :directory) = state;
    final picked = await pickTtInvoiceProject(
      context,
      directory: directory,
      clientId: filters.clientId,
      selected: filters.projectId,
    );
    if (picked == null) return;
    onChanged(filters.withProject(picked.id, clientId: picked.clientId));
  }

  @override
  Widget build(BuildContext context) {
    final TtInvoiceListState(:filters, :directory) = state;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: AppPickerField(
                height: 44,
                leading: Icons.business_outlined,
                value: directory.client(filters.clientId)?.name,
                placeholder: 'Все клиенты',
                onTap: () => _client(context),
                onClear: () => onChanged(filters.withClient('')),
              ),
            ),
            const SizedBox(width: 8),
            sections,
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: AppPickerField(
                height: 44,
                value: directory.project(filters.projectId)?.name,
                placeholder: 'Все проекты',
                onTap: () => _project(context),
                onClear: () => onChanged(filters.withProject('')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: filters.hasDates ? 3 : 2,
              child: AppPickerField(
                height: 44,
                icon: Icons.date_range_outlined,
                value: filters.hasDates
                    ? ttPeriodLabel(filters.dateFrom, filters.dateTo)
                    : null,
                placeholder: 'Дата счёта',
                onTap: () => _dates(context),
                onClear: () => onChanged(filters.withDates('', '')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard({
    required this.invoice,
    required this.client,
    required this.project,
    required this.busy,
    required this.onTap,
    required this.onDelete,
  });

  final TtInvoice invoice;
  final String client;
  final String project;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TtReportSurface(
      onTap: busy ? null : onTap,
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  client.isEmpty ? invoice.title : client,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              IconButton(
                onPressed: busy ? null : onDelete,
                visualDensity: VisualDensity.compact,
                tooltip: 'Удалить черновик',
                icon: busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: AppSpinner(strokeWidth: 2),
                      )
                    : AppIcon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
              ),
            ],
          ),
          if (project.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 10, bottom: 8),
              child: Text(
                project,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: AppHint(
                    '${invoice.title}\n'
                    '${ttFormatShortIso(invoice.issueDate, withYear: true)}'
                    ' · оплата до ${ttFormatShortIso(invoice.dueDate)}',
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  ttFormatMoney(invoice.total, invoice.currency),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
