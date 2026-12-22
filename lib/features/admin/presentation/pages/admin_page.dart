import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../bloc/admin_late_cubit.dart';
import '../bloc/admin_users_cubit.dart';
import '../widgets/admin_late_tab.dart';
import '../widgets/admin_users_tab.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.onOpenCard});

  final Future<void> Function(int userId) onOpenCard;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    context.read<AdminUsersCubit>().start();
    context.read<AdminLateCubit>().load();
  }

  Future<void> _openCard(int userId) async {
    await widget.onOpenCard(userId);
    if (mounted) await context.read<AdminUsersCubit>().refresh();
  }

  @override
  Widget build(BuildContext context) {
    final late = context.select<AdminLateCubit, int>(
      (cubit) => cubit.state.report?.late.length ?? 0,
    );
    return AppTabScaffold(
      selectedIndex: _tab,
      onSelected: (index) => setState(() => _tab = index),
      items: [
        const FloatingNavItem(
          label: 'Сотрудники',
          icon: Icons.people_outline_rounded,
          selectedIcon: Icons.people_rounded,
        ),
        FloatingNavItem(
          label: 'Опоздания',
          icon: Icons.schedule_rounded,
          selectedIcon: Icons.watch_later_rounded,
          badgeCount: late,
        ),
      ],
      body: ResponsivePageBody(
        edgeToEdge: true,
        child: _tab == 0
            ? AdminUsersTab(onOpenCard: _openCard)
            : const AdminLateTab(),
      ),
    );
  }
}
