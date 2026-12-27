import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';
import '../bloc/user_card_cubit.dart';
import '../widgets/user_basic_tab.dart';
import '../widgets/user_projects_tab.dart';
import '../widgets/user_rates_tab.dart';

enum UserCardTab { basic, rates, projects }

class UserCardPage extends StatefulWidget {
  const UserCardPage({super.key, this.initialTab = UserCardTab.basic});

  final UserCardTab initialTab;

  @override
  State<UserCardPage> createState() => _UserCardPageState();
}

class _UserCardPageState extends State<UserCardPage> {
  late UserCardTab _tab = widget.initialTab;

  UserCardCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _cubit.load();
    if (mounted) _open(_tab);
  }

  void _open(UserCardTab tab) {
    if (_cubit.state.user == null) return;
    switch (tab) {
      case UserCardTab.basic:
        break;
      case UserCardTab.rates:
        _cubit.openRates();
      case UserCardTab.projects:
        _cubit.openProjects();
    }
  }

  void _select(int index) {
    final tab = UserCardTab.values[index];
    setState(() => _tab = tab);
    _open(tab);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<UserCardCubit, UserCardState>(
        builder: (context, state) {
          final user = state.user;
          if (user == null) return _waiting(state);
          return AppTabScaffold(
            selectedIndex: _tab.index,
            onSelected: _select,
            items: const [
              FloatingNavItem(
                label: 'Основное',
                icon: Icons.person_outline_rounded,
                selectedIcon: Icons.person_rounded,
              ),
              FloatingNavItem(
                label: 'Ставки',
                icon: Icons.payments_outlined,
                selectedIcon: Icons.payments_rounded,
              ),
              FloatingNavItem(
                label: 'Проекты',
                icon: Icons.folder_outlined,
                selectedIcon: Icons.folder_rounded,
              ),
            ],
            body: ResponsivePageBody(
              edgeToEdge: true,
              child: Column(
                children: [
                  if (_tab != UserCardTab.basic)
                    PageGutter(child: _PersonLine(user: user)),
                  Expanded(
                    child: switch (_tab) {
                      UserCardTab.basic => const UserBasicTab(),
                      UserCardTab.rates => const UserRatesTab(),
                      UserCardTab.projects => const UserProjectsTab(),
                    },
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _waiting(UserCardState state) => Scaffold(
    body: Center(
      child: state.loading
          ? const AppSpinner()
          : AppEmptyState(
              icon: Icons.person_off_outlined,
              title: 'Не удалось открыть карточку',
              text: state.error,
              action: FilledButton(
                onPressed: _load,
                style: appButtonStyle,
                child: const Text('Повторить'),
              ),
            ),
    ),
  );
}

class _PersonLine extends StatelessWidget {
  const _PersonLine({required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AdminAvatar(user: user, size: 32),
      const SizedBox(width: 10),
      Expanded(
        child: Text.rich(
          TextSpan(
            text: user.title,
            style: adminTitleStyle(context),
            children: [
              if (user.position != null)
                TextSpan(
                  text: '  ${user.position}',
                  style: adminNoteStyle(context),
                ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}
