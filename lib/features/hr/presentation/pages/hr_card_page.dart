import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../bloc/hr_card_cubit.dart';
import '../bloc/hr_people_cubit.dart';
import '../hr_ui.dart';
import '../widgets/hr_documents_tab.dart';
import '../widgets/hr_equipment_tab.dart';
import '../widgets/hr_leave_tab.dart';
import '../widgets/hr_profile_tab.dart';

Future<void> openHrCard(
  BuildContext context,
  HrEnv env,
  AdminUser user, {
  required HrPeopleCubit people,
  required VoidCallback onOpenSchedule,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute(
    builder: (_) => MultiBlocProvider(
      providers: [
        BlocProvider.value(value: people),
        BlocProvider(
          create: (_) => HrCardCubit(
            repository: env.repository,
            inventory: env.inventory,
            userId: user.id,
            year: env.now().year,
            onPhoto: (version) => people.setPhoto(user.id, version),
          )..load(),
        ),
      ],
      child: HrCardPage(env: env, user: user, onOpenSchedule: onOpenSchedule),
    ),
  ),
);

enum _Tab { profile, documents, equipment, leave }

class HrCardPage extends StatefulWidget {
  const HrCardPage({
    super.key,
    required this.env,
    required this.user,
    required this.onOpenSchedule,
  });

  final HrEnv env;
  final AdminUser user;
  final VoidCallback onOpenSchedule;

  @override
  State<HrCardPage> createState() => _HrCardPageState();
}

class _HrCardPageState extends State<HrCardPage> {
  _Tab _tab = _Tab.profile;

  void _openSchedule() {
    Navigator.of(context).pop();
    widget.onOpenSchedule();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<HrCardCubit, HrCardState>(
    builder: (context, state) => Scaffold(
      appBar: AppBar(
        title: Text(_tab == _Tab.profile ? 'Сотрудник' : widget.user.title),
      ),
      body: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        child: AppTabScaffold(
          selectedIndex: _tab.index,
          onSelected: (index) => setState(() => _tab = _Tab.values[index]),
          items: [
            const FloatingNavItem(
              label: 'Профиль',
              icon: Icons.person_outline_rounded,
              selectedIcon: Icons.person_rounded,
            ),
            const FloatingNavItem(
              label: 'Документы',
              icon: Icons.description_outlined,
              selectedIcon: Icons.description_rounded,
            ),
            const FloatingNavItem(
              label: 'Техника',
              icon: Icons.devices_other_outlined,
              selectedIcon: Icons.devices_other_rounded,
            ),
            const FloatingNavItem(
              label: 'Отпуска',
              icon: Icons.beach_access_outlined,
              selectedIcon: Icons.beach_access_rounded,
            ),
          ],
          body: ResponsivePageBody(
            edgeToEdge: true,
            child: Builder(
              builder: (context) => Column(
                children: [
                  ProgressSlot(active: state.loading),
                  Expanded(
                    child: RefreshIndicator.adaptive(
                      onRefresh: context.read<HrCardCubit>().load,
                      child: ListView(
                        key: ValueKey(_tab),
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: PageInsets.list(context),
                        children: _content(state),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(HrCardState state) {
    if (_tab == _Tab.profile) {
      return [HrProfileTab(env: widget.env, user: widget.user)];
    }
    if (state.loading && state == const HrCardState()) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: AppSpinner()),
        ),
      ];
    }
    return [
      switch (_tab) {
        _Tab.documents => HrDocumentsTab(env: widget.env, state: state),
        _Tab.equipment => HrEquipmentTab(state: state),
        _ => HrLeaveTab(
          state: state,
          year: context.read<HrCardCubit>().year,
          onOpenSchedule: _openSchedule,
        ),
      },
    ];
  }
}
