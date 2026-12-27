import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../../domain/corr_logic.dart';
import '../../domain/corr_models.dart';
import '../../domain/corr_repository.dart';
import '../bloc/corr_card_cubit.dart';
import '../bloc/corr_list_cubit.dart';
import '../../../../core/files/file_device.dart';
import '../widgets/corr_card_sheet.dart';
import '../widgets/corr_filter_sheet.dart';
import '../widgets/corr_form.dart';
import '../widgets/corr_tile.dart';
import 'corr_letter_page.dart';

class CorrespondencePage extends StatefulWidget {
  const CorrespondencePage({
    super.key,
    required this.repository,
    this.device = const PlatformFileDevice(),
  });

  final CorrRepository repository;
  final FileDevice device;

  @override
  State<CorrespondencePage> createState() => _CorrespondencePageState();
}

class _CorrespondencePageState extends State<CorrespondencePage> {
  final _search = TextEditingController();

  CorrListCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _filter(CorrListState state) async {
    final filter = await showAppSheet<CorrFilter>(
      context: context,
      builder: (_) => CorrFilterSheet(
        filter: state.filter,
        repository: widget.repository,
        showPartner: state.tab != CorrTab.attention,
      ),
    );
    if (filter != null && mounted) _cubit.setFilter(filter);
  }

  Future<void> _write() async {
    final cubit = _cubit;
    final document = await Navigator.of(context, rootNavigator: true)
        .push<CorrDocument>(
          MaterialPageRoute(
            builder: (_) => CorrLetterPage(
              repository: widget.repository,
              device: widget.device,
              onSave: cubit.writeLetter,
            ),
          ),
        );
    if (document != null && mounted) _open(document);
  }

  Future<void> _create(CorrDirection direction) async {
    if (direction == CorrDirection.incoming) {
      return _form(CorrFormKind.incoming);
    }
    final action = await showAppActionSheet<(CorrFormKind?,)>(
      context: context,
      title: 'Новое исходящее',
      caption: '',
      icon: Icons.send_outlined,
      actions: const [
        AppSheetActionItem(
          value: (null,),
          icon: Icons.edit_outlined,
          label: 'Написать на бланке',
          hint: 'Приложение соберёт файл Word',
        ),
        AppSheetActionItem(
          value: (CorrFormKind.review,),
          icon: Icons.how_to_reg_outlined,
          label: 'Отправить на согласование',
          hint: 'Партнёр проверит письмо',
        ),
        AppSheetActionItem(
          value: (CorrFormKind.outgoing,),
          icon: Icons.note_add_outlined,
          label: 'Зарегистрировать готовое',
          hint: 'Документ сразу получит номер',
        ),
      ],
    );
    if (action == null || !mounted) return;
    final kind = action.$1;
    return kind == null ? _write() : _form(kind);
  }

  Future<void> _form(CorrFormKind kind) async {
    final cubit = _cubit;
    final result = await showAppSheet<CorrCreated>(
      context: context,
      builder: (_) => CorrForm(
        kind: kind,
        repository: widget.repository,
        device: widget.device,
        onSave: (draft) => cubit.create(draft, kind),
      ),
    );
    final document = result?.document;
    if (document == null || !mounted) return;
    if (result?.error case final error?) {
      _open(document, error: 'Черновик сохранён, но не отправлен. $error');
      return;
    }
    context.showAppMessage(
      kind == CorrFormKind.review
          ? 'Письмо отправлено на согласование'
          : 'Документ зарегистрирован: ${corrNumber(document)}',
    );
  }

  Future<void> _open(CorrDocument document, {String? error}) async {
    final cubit = _cubit;
    final message = await showAppSheet<String>(
      context: context,
      expand: true,
      builder: (_) => BlocProvider(
        create: (_) => CorrCardCubit(
          repository: widget.repository,
          document: document,
          onChanged: () => unawaited(cubit.load()),
        ),
        child: CorrCardSheet(
          repository: widget.repository,
          device: widget.device,
          user: cubit.user,
          onArchive: cubit.archive,
          onDelete: cubit.delete,
          error: error,
        ),
      ),
    );
    if (message != null && mounted) context.showAppMessage(message);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter < 500 &&
        _cubit.state.error == null) {
      _cubit.loadMore();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<CorrListCubit, CorrListState>(
        builder: (context, state) => AppTabScaffold(
          selectedIndex: state.direction.index,
          onSelected: (index) =>
              _cubit.selectDirection(CorrDirection.values[index]),
          items: [
            FloatingNavItem(
              label: 'Входящие',
              icon: Icons.inbox_outlined,
              selectedIcon: Icons.inbox_rounded,
              badgeCount: state.stats.incomingNew,
            ),
            FloatingNavItem(
              label: 'Исходящие',
              icon: Icons.send_outlined,
              selectedIcon: Icons.near_me_rounded,
              badgeCount: state.stats.outgoingPending,
            ),
          ],
          body: ResponsivePageBody(
            edgeToEdge: true,
            child: Builder(builder: (context) => _body(context, state)),
          ),
        ),
      );

  Widget _body(BuildContext context, CorrListState state) => Column(
    children: [
      PageGutter(
        child: Row(
          children: [
            Expanded(
              child: AppSearchField(
                controller: _search,
                hint: 'Тема, номер, адресат',
                onChanged: _cubit.setSearch,
              ),
            ),
            const SizedBox(width: 8),
            AppToolButton(
              icon: Icons.tune_rounded,
              tooltip: 'Фильтр',
              badge: state.filter.count,
              onPressed: () => _filter(state),
            ),
            const SizedBox(width: 8),
            AppToolButton(
              icon: Icons.add_rounded,
              tooltip: state.direction == CorrDirection.incoming
                  ? 'Новое входящее'
                  : 'Новое исходящее',
              filled: true,
              onPressed: () => _create(state.direction),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 40,
        child: ListView(
          padding: PageInsets.horizontal(context),
          scrollDirection: Axis.horizontal,
          children: [
            for (final tab in corrTabs(_cubit.user))
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(tab.label),
                  selected: tab == state.tab,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _cubit.selectTab(tab),
                ),
              ),
          ],
        ),
      ),
      SizedBox(
        height: 10,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: state.loading && state.items.isNotEmpty
              ? const LinearProgressIndicator(minHeight: 2)
              : null,
        ),
      ),
      if (state.error case final error?)
        PageGutter(child: AppErrorBanner(error, onRetry: _cubit.retry)),
      Expanded(
        child: RefreshIndicator.adaptive(
          onRefresh: _cubit.load,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: _list(context, state),
          ),
        ),
      ),
    ],
  );

  Widget _list(BuildContext context, CorrListState state) {
    final attention = _attention(state);
    final top = [
      ?attention,
      if (state.loading && state.items.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: AppSpinner()),
        )
      else if (state.items.isEmpty && state.error == null)
        AppEmptyState(
          icon: Icons.mail_outline,
          title: 'Писем нет',
          text: state.search.isEmpty && state.filter.count == 0
              ? null
              : 'Попробуйте изменить поиск или фильтр',
        ),
    ];
    final count = state.items.length;
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: PageInsets.list(context),
      itemCount: top.length + count + 1,
      itemBuilder: (context, index) {
        if (index < top.length) return top[index];
        final at = index - top.length;
        if (at < count) {
          final document = state.items[at];
          return CorrTile(
            key: ValueKey(document.id),
            document: document,
            onTap: () => _open(document),
          );
        }
        return state.loadingMore
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: AppSpinner()),
              )
            : const SizedBox.shrink();
      },
    );
  }

  Widget? _attention(CorrListState state) {
    if (state.tab == CorrTab.attention || !hasCorrAttention(_cubit.user)) {
      return null;
    }
    final other = CorrDirection.values[1 - state.direction.index];
    final direction = [
      state.direction,
      other,
    ].where((item) => state.stats.of(item) > 0).firstOrNull;
    if (direction == null) return null;
    final count = state.stats.of(direction);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _cubit.showAttention(direction),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                AppIcon(
                  Icons.pending_actions_rounded,
                  size: 20,
                  color: scheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    direction == CorrDirection.incoming
                        ? 'Входящие ждут вашего просмотра: $count'
                        : 'Исходящие ждут вашего согласования: $count',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                AppIcon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: scheme.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
