import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/vacation_schedule_models.dart';
import '../../domain/utils/vacation_staff.dart';
import '../bloc/vacation_cubit.dart';
import '../bloc/vacation_staff_cubit.dart';
import '../vacation_env.dart';
import '../vacation_ui.dart';
import 'vacation_person_page.dart';

Future<void> openVacationStaff(BuildContext context) {
  final env = context.read<VacationEnv>();
  final vacation = context.read<VacationCubit>();
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      builder: (_) => BlocProvider(
        create: (_) => VacationStaffCubit(
          schedule: env.schedule,
          year: vacation.state.year,
        )..load(),
        child: VacationStaffPage(env: env, onChanged: vacation.refresh),
      ),
    ),
  );
}

class VacationStaffPage extends StatefulWidget {
  const VacationStaffPage({
    super.key,
    required this.env,
    required this.onChanged,
  });

  final VacationEnv env;
  final VoidCallback onChanged;

  @override
  State<VacationStaffPage> createState() => _VacationStaffPageState();
}

class _VacationStaffPageState extends State<VacationStaffPage> {
  final _search = TextEditingController();
  String _query = '';

  Future<void> _pickYear(VacationStaffCubit cubit, int current) async {
    final next = await showAppActionSheet<int>(
      context: context,
      icon: Icons.calendar_month_outlined,
      caption: 'Сотрудники графика',
      title: 'Год',
      actions: [
        for (var year = current + 2; year >= current - 3; year--)
          AppSheetActionItem(
            value: year,
            icon: Icons.calendar_today_outlined,
            label: '$year',
            selected: year == current,
          ),
      ],
    );
    if (next == null || next == current || !mounted) return;
    await cubit.load(year: next);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(SchedulePerson person) async {
    final cubit = context.read<VacationStaffCubit>();
    final changed = await openVacationPerson(
      context,
      widget.env,
      person,
      year: cubit.state.year,
    );
    if (!changed) return;
    widget.onChanged();
    if (!cubit.isClosed) await cubit.load(sync: false);
  }

  Widget _row(
    VacationStaffState state,
    SchedulePerson person, {
    bool hidden = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: VacationCard(
      onTap: () => _open(person),
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      child: Row(
        children: [
          VacationAvatar(name: person.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (person.authUserId == null)
                  const AppHint('Не привязан к пользователю')
                else if (person.email != null)
                  AppHint(person.email!),
              ],
            ),
          ),
          if (state.busy.contains(person.id))
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox.square(dimension: 20, child: AppSpinner()),
            )
          else
            IconButton(
              tooltip: hidden ? 'Вернуть в график' : 'Скрыть для всех',
              onPressed: () => context.read<VacationStaffCubit>().setHidden(
                person,
                hidden: !hidden,
              ),
              icon: AppIcon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 20,
              ),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Сотрудники графика')),
    body: BlocConsumer<VacationStaffCubit, VacationStaffState>(
      listenWhen: (before, after) =>
          after.message != null && before.message != after.message,
      listener: (context, state) => context.showAppMessage(state.message!.text),
      builder: (context, state) {
        final cubit = context.read<VacationStaffCubit>();
        final groups = groupStaff(state.visible, state.teams, query: _query);
        final hidden = groupStaff(
          state.hiddenPeople,
          const [],
          query: _query,
        ).expand((group) => group.people).toList();
        return ResponsivePageBody(
          edgeToEdge: true,
          child: Builder(
            builder: (context) => RefreshIndicator.adaptive(
              onRefresh: cubit.load,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: PageInsets.list(context),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverList.list(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: AppSearchField(
                                    controller: _search,
                                    hint: 'Имя или почта',
                                    onChanged: (query) =>
                                        setState(() => _query = query),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AppDropButton(
                                  label: '${state.year}',
                                  tooltip: 'Год графика',
                                  onTap: () => _pickYear(cubit, state.year),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const AppHint(
                              'Новые учётные записи попадают в график сами, '
                              'когда открывается этот список.',
                            ),
                            if (state.syncError != null && !state.loading) ...[
                              const SizedBox(height: 6),
                              AppHint(
                                'Новых сотрудников добавить не удалось: '
                                '${state.syncError}',
                                error: true,
                              ),
                            ],
                            if (state.error != null) ...[
                              const SizedBox(height: 10),
                              AppErrorBanner(state.error!, onRetry: cubit.load),
                            ],
                            if (state.loading && !state.loaded)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 48),
                                child: Center(child: AppSpinner()),
                              ),
                            if (state.loaded &&
                                groups.isEmpty &&
                                hidden.isEmpty)
                              const VacationMessage(
                                icon: Icons.groups_outlined,
                                title: 'Никого не нашли',
                              ),
                          ],
                        ),
                        for (final group in groups) ...[
                          SliverToBoxAdapter(
                            child: VacationSectionTitle(
                              '${group.name} · ${group.people.length}',
                            ),
                          ),
                          SliverList.builder(
                            itemCount: group.people.length,
                            itemBuilder: (_, index) =>
                                _row(state, group.people[index]),
                          ),
                        ],
                        if (hidden.isNotEmpty) ...[
                          SliverToBoxAdapter(
                            child: VacationSectionTitle(
                              'Скрытые для всех · ${hidden.length}',
                            ),
                          ),
                          SliverList.builder(
                            itemCount: hidden.length,
                            itemBuilder: (_, index) =>
                                _row(state, hidden[index], hidden: true),
                          ),
                        ],
                      ],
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
}
