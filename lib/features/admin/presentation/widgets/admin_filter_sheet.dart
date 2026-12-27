import 'package:flutter/material.dart';

import '../../../../core/widgets/app_sheet.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';

Future<AdminUsersFilter?> showAdminFilterSheet(
  BuildContext context,
  AdminUsersFilter filter,
  Map<String, int> counts,
) => showAppSheet<AdminUsersFilter>(
  context: context,
  builder: (_) => _FilterSheet(filter: filter, counts: counts),
);

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.filter, required this.counts});

  final AdminUsersFilter filter;
  final Map<String, int> counts;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _role = widget.filter.role;
  late bool _archived = widget.filter.includeArchived;

  Widget _roleRow(String? role) {
    final selected = _role == role;
    return AppSheetAction(
      icon: role == null ? Icons.groups_outlined : roleIcon(role),
      label: role ?? 'Все роли',
      selected: selected,
      trailing: selected
          ? null
          : Text(
              role == null ? '' : '${widget.counts[role] ?? 0}',
              style: adminNoteStyle(context),
            ),
      onTap: () => setState(() => _role = role),
    );
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: const AppSheetHeader(
      icon: Icons.tune_rounded,
      title: 'Фильтр сотрудников',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _roleRow(null),
        for (final role in adminRoles) _roleRow(role),
        const AppSheetDivider(),
        SwitchListTile.adaptive(
          value: _archived,
          onChanged: (value) => setState(() => _archived = value),
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: Text(
            'Показывать архивных',
            style: adminTitleStyle(context).copyWith(fontSize: 14),
          ),
        ),
      ],
    ),
    footer: AppSheetFooterButtons(
      secondaryLabel: 'Сбросить',
      onSecondary: () =>
          Navigator.pop(context, AdminUsersFilter(query: widget.filter.query)),
      primaryLabel: 'Показать',
      onPrimary: () => Navigator.pop(
        context,
        AdminUsersFilter(
          query: widget.filter.query,
          role: _role,
          includeArchived: _archived,
        ),
      ),
    ),
  );
}
