import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../domain/hr_logic.dart';
import '../bloc/hr_people_cubit.dart';
import '../hr_ui.dart';
import '../widgets/hr_filter_sheet.dart';
import 'hr_card_page.dart';

class HrPage extends StatefulWidget {
  const HrPage({super.key, required this.env, required this.onOpenSchedule});

  final HrEnv env;
  final VoidCallback onOpenSchedule;

  @override
  State<HrPage> createState() => _HrPageState();
}

class _HrPageState extends State<HrPage> {
  final _search = TextEditingController();

  HrPeopleCubit get _cubit => context.read();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _filter(HrPeopleState state) async {
    final filter = await showHrFilterSheet(
      context,
      state.filter,
      positions: hrPositions(state.staff),
      roles: hrRoles(state.staff),
    );
    if (filter != null && mounted) {
      _cubit.apply(filter.withQuery(_cubit.state.filter.query));
    }
  }

  void _reset() {
    _search.clear();
    _cubit.apply(const HrFilter());
  }

  void _open(AdminUser user) => openHrCard(
    context,
    widget.env,
    user,
    people: _cubit,
    onOpenSchedule: widget.onOpenSchedule,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ResponsivePageBody(
      edgeToEdge: true,
      child: BlocBuilder<HrPeopleCubit, HrPeopleState>(
        builder: (context, state) => Column(
          children: [
            const SizedBox(height: 10),
            PageGutter(
              child: Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: _search,
                      hint: 'Имя, почта или должность',
                      onChanged: _cubit.search,
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppToolButton(
                    icon: Icons.tune_rounded,
                    tooltip: 'Фильтр и сортировка',
                    badge: state.filter.count,
                    onPressed: () => _filter(state),
                  ),
                  const SizedBox(width: 8),
                  AppToolButton(
                    icon: Icons.calendar_month_outlined,
                    tooltip: 'График отпусков',
                    onPressed: widget.onOpenSchedule,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(child: _list(context, state)),
          ],
        ),
      ),
    ),
  );

  Widget _list(BuildContext context, HrPeopleState state) {
    final people = state.visible;
    final stats = hrStats(state.staff, state.photos);
    final top = [
      if (state.error case final error?)
        AppErrorBanner(error, onRetry: _cubit.load),
      if (state.loaded)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: AdminStats([
            AdminStat('${stats.total}', 'Всего'),
            AdminStat('${stats.photos}', 'С фото'),
            AdminStat('${stats.partners}', 'Партнёры'),
            AdminStat('${stats.positions}', 'Должности'),
          ]),
        ),
      if (people.isEmpty)
        if (state.loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: AppSpinner()),
          )
        else if (state.error == null)
          AppEmptyState(
            icon: Icons.groups_outlined,
            title: state.staff.isEmpty
                ? 'Сотрудников пока нет'
                : 'Никого не нашли',
            text: state.staff.isEmpty
                ? null
                : 'Измените запрос или сбросьте фильтр',
            action: state.staff.isEmpty
                ? null
                : OutlinedButton(
                    onPressed: _reset,
                    child: const Text('Сбросить'),
                  ),
          ),
    ];
    return RefreshIndicator.adaptive(
      onRefresh: _cubit.load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: PageInsets.list(context),
        itemCount: top.length + people.length,
        itemBuilder: (context, index) {
          if (index < top.length) return top[index];
          final user = people[index - top.length];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _PersonCard(
              key: ValueKey(user.id),
              env: widget.env,
              user: user,
              version: state.photos[user.id],
              onTap: () => _open(user),
            ),
          );
        },
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    super.key,
    required this.env,
    required this.user,
    required this.version,
    required this.onTap,
  });

  final HrEnv env;
  final AdminUser user;
  final String? version;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AdminCard(
    onTap: onTap,
    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
    child: Row(
      children: [
        HrPhoto(photos: env.photos, user: user, version: version),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: adminTitleStyle(context),
              ),
              const SizedBox(height: 1),
              Text(
                hrPosition(user),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: adminNoteStyle(context),
              ),
              if (user.email.isNotEmpty && user.email != user.title)
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: adminNoteStyle(context),
                ),
              const SizedBox(height: 6),
              HrRoleTag(user: user),
            ],
          ),
        ),
        const SizedBox(width: 6),
        AppIcon(
          Icons.chevron_right_rounded,
          size: 20,
          color: Theme.of(
            context,
          ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
        ),
      ],
    ),
  );
}
