import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/entities/tt_report_filters.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/tt_access.dart';
import '../../domain/tt_report_logic.dart';
import '../../time_tracking_composition.dart';
import '../bloc/tt_confirmations_cubit.dart';
import '../bloc/tt_report_builder_cubit.dart';
import '../pages/report_preview_page.dart';
import '../tt_report_ui.dart';
import '../widgets/tt_report_builder_view.dart';
import '../widgets/tt_report_confirmations_view.dart';
import '../widgets/tt_report_toolbar.dart';

class TtReportsPanel extends StatefulWidget {
  const TtReportsPanel({
    super.key,
    this.today,
    this.user,
    this.initialPendingCount = 0,
    this.openReviews = false,
    this.onPendingCountChanged,
    this.save = saveTtReportFile,
  });

  final DateTime? today;
  final User? user;
  final int initialPendingCount;
  final bool openReviews;
  final ValueChanged<int>? onPendingCountChanged;
  final TtReportFileSaver save;

  @override
  State<TtReportsPanel> createState() => _TtReportsPanelState();
}

class _TtReportsPanelState extends State<TtReportsPanel> {
  late final TtReportBuilderCubit _builder;
  late final TtPendingReportsCubit _pending;
  late final TtConfirmedReportsCubit _confirmed;
  late int _pendingCount = widget.initialPendingCount;
  int _waiting = 0;

  @override
  void initState() {
    super.initState();
    final deps = TimeTrackingRouteDependencies.of(context);
    final auth = context.read<AuthBloc?>()?.state;
    final user = widget.user ?? (auth is AuthAuthenticated ? auth.user : null);
    final today = widget.today ?? DateTime.now();
    _builder = TtReportBuilderCubit(
      reports: deps.reports,
      tracking: deps.tracking,
      prefs: deps.reportPrefs,
      today: today,
      user: user,
    );
    _pending = TtPendingReportsCubit(reports: deps.reports, user: user);
    _confirmed = TtConfirmedReportsCubit(
      reports: deps.reports,
      today: today,
      user: user,
    );
    unawaited(
      _builder.start().whenComplete(() {
        if (mounted && widget.openReviews) _select(TtReportSection.forReview);
      }),
    );
    unawaited(_pending.load());
    if (_builder.state.filters.section == TtReportSection.partnerConfirmed) {
      unawaited(_confirmed.load());
    }
  }

  @override
  void dispose() {
    unawaited(_builder.close());
    unawaited(_pending.close());
    unawaited(_confirmed.close());
    super.dispose();
  }

  void _select(TtReportSection section) {
    final current = _builder.state.filters;
    if (section == current.section) return;
    if (section == TtReportSection.partnerConfirmed &&
        !_confirmed.state.loaded) {
      unawaited(_confirmed.load());
    }
    unawaited(_builder.apply(current.withSection(section, _builder.today)));
  }

  Future<void> _preview(TtReportPreviewArgs args) async {
    var changed = false;
    await context.push(
      AppRoutes.timeTrackingReportPreview,
      extra: ReportPreviewRequest(args: args, onChanged: () => changed = true),
    );
    if (!changed || !mounted) return;
    unawaited(_builder.refresh());
    unawaited(_pending.load());
    if (_confirmed.state.loaded) unawaited(_confirmed.load());
  }

  Future<void> _invoice(TtPartnerConfirmation item) async {
    final id = item.invoiceId.isNotEmpty
        ? item.invoiceId
        : await context.push<String>(
            AppRoutes.newInvoicePath(
              projectId: item.projectId,
              from: item.dateFrom,
              to: item.dateTo,
            ),
          );
    if (id == null || !mounted) return;
    await context.push<void>(AppRoutes.timeTrackingInvoicePath(id));
    if (mounted) unawaited(_confirmed.load());
  }

  void _pendingLoaded(BuildContext context, TtConfirmationsState state) {
    if (!state.loaded || state.loading) return;
    if (state.allScope || state.priority != null) return;
    final waiting = state.items
        .where((item) => canSignConfirmation(item, _pending.user))
        .length;
    if (waiting != _waiting || state.total != _pendingCount) {
      setState(() {
        _waiting = waiting;
        _pendingCount = state.total;
      });
    }
    widget.onPendingCountChanged?.call(state.total);
  }

  void _message(String? text) {
    if (text != null && mounted) context.showAppMessage(text);
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<TtReportBuilderCubit, TtReportBuilderState>(
        bloc: _builder,
        listenWhen: (a, b) => a.messageId != b.messageId,
        listener: (_, state) => _message(state.message),
      ),
      BlocListener<TtReportBuilderCubit, TtReportBuilderState>(
        bloc: _builder,
        listenWhen: (a, b) => a.submitting.length > b.submitting.length,
        listener: (_, _) => unawaited(_pending.load()),
      ),
      for (final cubit in <TtConfirmationsCubit>[_pending, _confirmed]) ...[
        BlocListener<TtConfirmationsCubit, TtConfirmationsState>(
          bloc: cubit,
          listenWhen: (a, b) => a.messageId != b.messageId,
          listener: (_, state) => _message(state.message),
        ),
        BlocListener<TtConfirmationsCubit, TtConfirmationsState>(
          bloc: cubit,
          listenWhen: (a, b) => a.changes != b.changes,
          listener: (_, _) {
            unawaited(_builder.loadReviews());
            final other = cubit == _pending ? _confirmed : _pending;
            if (other.state.loaded) unawaited(other.load());
          },
        ),
      ],
      BlocListener<TtConfirmationsCubit, TtConfirmationsState>(
        bloc: _pending,
        listener: _pendingLoaded,
      ),
    ],
    child: BlocProvider.value(
      value: _builder,
      child:
          BlocSelector<
            TtReportBuilderCubit,
            TtReportBuilderState,
            (TtReportSection, List<TtReportFilterUser>)
          >(
            selector: (state) => (state.filters.section, state.users),
            builder: (context, data) => _body(data.$1, data.$2),
          ),
    ),
  );

  Widget _body(TtReportSection section, List<TtReportFilterUser> users) {
    final people = TtPeople({for (final u in users) u.id: u});
    final sections = TtReportSectionButton(
      current: section,
      pendingCount: _pendingCount,
      onSelected: _select,
    );
    return Column(
      children: [
        if (section.isBuilder) TtReportToolbar(sections: sections),
        Expanded(
          child: switch (section) {
            TtReportSection.forReview => TtReportConfirmationsView(
              key: const ValueKey('pending'),
              cubit: _pending,
              people: people,
              sections: sections,
              onPreview: _preview,
              save: widget.save,
            ),
            TtReportSection.partnerConfirmed => TtReportConfirmationsView(
              key: const ValueKey('confirmed'),
              cubit: _confirmed,
              people: people,
              sections: sections,
              onPreview: _preview,
              onInvoice: canManageInvoices(_confirmed.user) ? _invoice : null,
              save: widget.save,
            ),
            _ => TtReportBuilderView(
              onPreview: _preview,
              waiting: _waiting,
              onOpenReviews: () => _select(TtReportSection.forReview),
              save: widget.save,
            ),
          },
        ),
      ],
    );
  }
}
