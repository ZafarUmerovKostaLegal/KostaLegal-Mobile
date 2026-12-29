import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../time_tracking_composition.dart';
import '../bloc/tt_invoice_list_cubit.dart';
import '../bloc/tt_invoice_stats_cubit.dart';
import '../widgets/tt_invoice_list_view.dart';
import '../widgets/tt_invoice_registry_view.dart';
import '../widgets/tt_invoice_stats_view.dart';

enum TtInvoiceSection {
  drafts('Черновики', Icons.edit_note_rounded),
  registry('Реестр', Icons.table_rows_outlined),
  statistics('Статистика', Icons.insights_outlined);

  const TtInvoiceSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

class TtInvoicesPanel extends StatefulWidget {
  const TtInvoicesPanel({super.key, this.onOpenReports});

  final VoidCallback? onOpenReports;

  @override
  State<TtInvoicesPanel> createState() => _TtInvoicesPanelState();
}

class _TtInvoicesPanelState extends State<TtInvoicesPanel> {
  late final _deps = TimeTrackingRouteDependencies.of(context);
  late final TtInvoiceListCubit _list;
  late final TtInvoiceStatsCubit _stats;
  TtInvoiceSection _section = TtInvoiceSection.drafts;

  @override
  void initState() {
    super.initState();
    _list = TtInvoiceListCubit(_deps.invoices);
    _stats = TtInvoiceStatsCubit(
      invoices: _deps.invoices,
      registry: _deps.registry,
    );
    unawaited(_list.start());
  }

  @override
  void dispose() {
    unawaited(_list.close());
    unawaited(_stats.close());
    super.dispose();
  }

  void _select(TtInvoiceSection section) {
    if (section == _section) return;
    if (section == TtInvoiceSection.statistics) unawaited(_stats.load());
    setState(() => _section = section);
  }

  Future<void> _pickSection() async {
    final next = await showAppActionSheet<TtInvoiceSection>(
      context: context,
      icon: Icons.receipt_long_outlined,
      caption: 'Счета',
      title: 'Раздел',
      actions: [
        for (final section in TtInvoiceSection.values)
          AppSheetActionItem(
            value: section,
            icon: section.icon,
            label: section.label,
            selected: section == _section,
          ),
      ],
    );
    if (next != null && mounted) _select(next);
  }

  Future<void> _open(String id) async {
    await context.push(AppRoutes.timeTrackingInvoicePath(id));
    if (mounted) unawaited(_list.refresh());
  }

  Future<void> _create() async {
    final route = await showAppActionSheet<String>(
      context: context,
      icon: Icons.receipt_long_outlined,
      caption: 'Счета',
      title: 'Новый счёт',
      actions: const [
        AppSheetActionItem(
          value: AppRoutes.timeTrackingNewInvoice,
          icon: Icons.folder_outlined,
          label: 'По одному проекту',
          hint: 'Часы и расходы проекта или своя сумма',
        ),
        AppSheetActionItem(
          value: AppRoutes.timeTrackingCombinedInvoice,
          icon: Icons.folder_copy_outlined,
          label: 'Общий счёт',
          hint: 'Несколько проектов, одна или несколько компаний',
        ),
      ],
    );
    if (route == null || !mounted) return;
    final id = await context.push<String>(route);
    if (!mounted) return;
    if (id == null) {
      unawaited(_list.refresh());
    } else {
      await _open(id);
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<TtInvoiceListCubit, TtInvoiceListState>(
        bloc: _list,
        listenWhen: (a, b) => a.messageId != b.messageId,
        listener: (context, state) => context.showAppMessage(state.message!),
        child: switch (_section) {
          TtInvoiceSection.drafts => TtInvoiceListView(
            cubit: _list,
            sections: _sections(),
            onOpen: (invoice) => _open(invoice.id),
            onCreate: _create,
            onOpenReports: widget.onOpenReports,
          ),
          TtInvoiceSection.registry => TtInvoiceRegistryView(
            invoices: _deps.invoices,
            registry: _deps.registry,
            sections: _sections(),
            onOpenInvoice: _open,
          ),
          TtInvoiceSection.statistics => TtInvoiceStatsView(
            cubit: _stats,
            sections: _sections(),
          ),
        },
      );

  Widget _sections() => AppDropButton(
    label: _section.label,
    tooltip: 'Раздел счетов',
    onTap: _pickSection,
  );
}
