import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_report_models.dart';
import '../tt_report_ui.dart';

Future<List<int>?> pickTtReportUsers(
  BuildContext context, {
  required List<TtReportFilterUser> users,
  required List<int> selected,
}) => showAppSheet<List<int>>(
  context: context,
  expand: true,
  builder: (_) => TtReportUserPickerSheet(users: users, selected: selected),
);

Future<int?> pickTtReportUser(
  BuildContext context, {
  required List<TtReportFilterUser> users,
  required String title,
}) => showAppSheet<int>(
  context: context,
  expand: true,
  builder: (_) => TtReportUserPickerSheet(users: users, title: title),
);

class TtReportUserPickerSheet extends StatefulWidget {
  const TtReportUserPickerSheet({
    super.key,
    required this.users,
    this.selected,
    this.title = 'Сотрудники',
  });

  final List<TtReportFilterUser> users;
  final List<int>? selected;
  final String title;

  @override
  State<TtReportUserPickerSheet> createState() =>
      _TtReportUserPickerSheetState();
}

class _TtReportUserPickerSheetState extends State<TtReportUserPickerSheet> {
  late final _selected = {...?widget.selected};
  final _search = TextEditingController();

  bool get _many => widget.selected != null;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _tap(int id) {
    if (!_many) return Navigator.of(context).pop(id);
    setState(() => _selected.remove(id) || _selected.add(id));
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final people = TtPeople({for (final u in widget.users) u.id: u});
    final found = [
      for (final u in widget.users)
        if ('${u.displayName} ${u.email}'.toLowerCase().contains(q)) u,
    ];
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.people_outline_rounded,
        title: widget.title,
        subtitle: _many
            ? (_selected.isEmpty
                  ? 'Показаны все'
                  : 'Выбрано: ${_selected.length}')
            : null,
        trailing: _selected.isEmpty
            ? null
            : TextButton(
                onPressed: () => setState(_selected.clear),
                child: const Text('Сбросить'),
              ),
        onClose: () => Navigator.of(context).pop(),
      ),
      scrollable: false,
      body: Column(
        children: [
          AppSearchField(
            controller: _search,
            hint: 'Имя или почта',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: found.isEmpty
                ? const Center(child: AppHint('Никого не нашли'))
                : ListView.builder(
                    itemCount: found.length,
                    itemBuilder: (_, i) {
                      final user = found[i];
                      return AppSheetAction(
                        key: ValueKey(user.id),
                        icon: Icons.person_outline_rounded,
                        leading: people.avatar(user.id, size: 34),
                        label: user.displayName,
                        hint: user.email == user.displayName
                            ? null
                            : user.email,
                        selected: _selected.contains(user.id),
                        trailing: _many
                            ? AppIcon(
                                _selected.contains(user.id)
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                color: _selected.contains(user.id)
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(
                                        context,
                                      ).colorScheme.outlineVariant,
                              )
                            : null,
                        onTap: () => _tap(user.id),
                      );
                    },
                  ),
          ),
        ],
      ),
      footer: _many
          ? AppSheetFooterButtons(
              primaryLabel: 'Применить',
              onPrimary: () => Navigator.of(context).pop(_selected.toList()),
            )
          : null,
    );
  }
}
