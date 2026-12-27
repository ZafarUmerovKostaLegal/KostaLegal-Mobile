import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';
import '../bloc/admin_users_cubit.dart';
import 'admin_filter_sheet.dart';
import 'admin_user_sheet.dart';
import 'admin_user_tile.dart';

class AdminUsersTab extends StatefulWidget {
  const AdminUsersTab({super.key, required this.onOpenCard});

  final ValueChanged<int> onOpenCard;

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> {
  late final _search = TextEditingController(
    text: context.read<AdminUsersCubit>().state.filter.query,
  );

  AdminUsersCubit get _cubit => context.read();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _filter() async {
    final state = _cubit.state;
    final filter = await showAdminFilterSheet(
      context,
      state.filter,
      state.summary.roles,
    );
    if (filter != null && mounted) {
      _cubit.filterBy(
        role: filter.role,
        includeArchived: filter.includeArchived,
      );
    }
  }

  bool _onScroll(ScrollNotification scroll) {
    if (scroll.metrics.axis == Axis.vertical &&
        scroll.metrics.extentAfter < 600) {
      _cubit.loadMore();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AdminUsersCubit, AdminUsersState>(
        builder: (context, state) => Column(
          children: [
            PageGutter(
              child: Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: _search,
                      hint: 'Имя, почта или роль',
                      onChanged: _cubit.search,
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppToolButton(
                    icon: Icons.tune_rounded,
                    tooltip: 'Фильтр',
                    badge: state.filter.activeCount,
                    onPressed: _filter,
                  ),
                ],
              ),
            ),
            ProgressSlot(active: state.loading && state.users.isNotEmpty),
            Expanded(
              child: RefreshIndicator.adaptive(
                onRefresh: _cubit.refresh,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: _list(context, state),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _list(BuildContext context, AdminUsersState state) {
    final gutter = PageInsets.gutterOf(context);
    final error = state.error;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth - gutter * 2 >= 620 ? 2 : 1;
        return CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(gutter, 2, gutter, 10),
              sliver: SliverList.list(
                children: [
                  if (error != null)
                    AppErrorBanner(
                      state.users.isEmpty
                          ? 'Не удалось загрузить сотрудников: $error'
                          : error,
                      onRetry: _cubit.refresh,
                    ),
                  if (state.summary.total > 0) _summary(state.summary),
                ],
              ),
            ),
            if (state.users.isEmpty)
              SliverToBoxAdapter(child: _placeholder(state))
            else
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                sliver: SliverList.separated(
                  itemCount: (state.users.length / columns).ceil(),
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, row) => columns == 1
                      ? _tile(state, state.users[row])
                      : _pair(state, row * 2),
                ),
              ),
            SliverToBoxAdapter(child: _footer(context, state)),
          ],
        );
      },
    );
  }

  Widget _summary(AdminUsersSummary summary) => AdminCard(
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
    child: AdminStats([
      AdminStat('${summary.total}', 'Всего'),
      AdminStat('${summary.active}', 'Активны', adminSuccess),
      AdminStat(
        '${summary.blocked}',
        'Блок',
        summary.blocked > 0 ? adminDanger : null,
      ),
      AdminStat('${summary.archived}', 'Архив'),
      AdminStat('${summary.roles.length}', 'Ролей'),
    ]),
  );

  Widget _footer(BuildContext context, AdminUsersState state) => Padding(
    padding: EdgeInsets.only(
      top: 18,
      bottom: 6 + MediaQuery.paddingOf(context).bottom,
    ),
    child: state.loadingMore
        ? const Center(
            child: SizedBox.square(
              dimension: 24,
              child: AppSpinner(strokeWidth: 2.5),
            ),
          )
        : null,
  );

  Widget _pair(AdminUsersState state, int first) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _tile(state, state.users[first])),
        const SizedBox(width: 8),
        Expanded(
          child: first + 1 < state.users.length
              ? _tile(state, state.users[first + 1])
              : const SizedBox.shrink(),
        ),
      ],
    ),
  );

  Widget _tile(AdminUsersState state, AdminUser user) => AdminUserTile(
    key: ValueKey(user.id),
    user: user,
    isYou: user.id == _cubit.access.userId,
    busy: state.busy.contains(user.id),
    onTap: () =>
        showAdminUserSheet(context, user: user, onOpenCard: widget.onOpenCard),
  );

  Widget _placeholder(AdminUsersState state) {
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 72),
        child: Center(child: AppSpinner()),
      );
    }
    if (state.error != null) return const SizedBox.shrink();
    return const AppEmptyState(
      icon: Icons.person_search_outlined,
      title: 'Сотрудники не найдены',
      text: 'Измените запрос или фильтр.',
    );
  }
}
