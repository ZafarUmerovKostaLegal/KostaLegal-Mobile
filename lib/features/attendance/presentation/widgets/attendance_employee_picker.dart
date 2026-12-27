import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';

import '../../domain/utils/attendance_logic.dart';
import '../attendance_ui.dart';

Future<Set<String>?> showAttendanceEmployeePicker({
  required BuildContext context,
  required List<AttendanceEmployee> employees,
  required Set<String> selected,
}) {
  return showAppSheet<Set<String>>(
    context: context,
    expand: true,
    builder: (_) =>
        _EmployeePickerSheet(employees: employees, initial: selected),
  );
}

class AttendanceSelectedEmployees extends StatelessWidget {
  const AttendanceSelectedEmployees({
    super.key,
    required this.employees,
    required this.selected,
    required this.onChanged,
    required this.onOpen,
  });

  final List<AttendanceEmployee> employees;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final names = {for (final e in employees) e.key: e.name};
    final keys = selected.toList();
    final shown = keys.take(3).toList();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final key in shown)
          InputChip(
            label: Text(names[key] ?? 'Сотрудник'),
            visualDensity: VisualDensity.compact,
            onPressed: onOpen,
            onDeleted: () => onChanged({...selected}..remove(key)),
          ),
        if (keys.length > shown.length)
          ActionChip(
            label: Text('+${keys.length - shown.length}'),
            visualDensity: VisualDensity.compact,
            onPressed: onOpen,
          ),
        TextButton(
          onPressed: () => onChanged(const {}),
          child: const Text('Все сотрудники'),
        ),
      ],
    );
  }
}

class _EmployeePickerSheet extends StatefulWidget {
  const _EmployeePickerSheet({required this.employees, required this.initial});

  final List<AttendanceEmployee> employees;
  final Set<String> initial;

  @override
  State<_EmployeePickerSheet> createState() => _EmployeePickerSheetState();
}

class _EmployeePickerSheetState extends State<_EmployeePickerSheet> {
  late final Set<String> _selected = {...widget.initial};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final q = _query.trim().toLowerCase();
    final list = q.isEmpty
        ? widget.employees
        : widget.employees
              .where(
                (e) =>
                    e.name.toLowerCase().contains(q) ||
                    e.subtitle.toLowerCase().contains(q),
              )
              .toList();
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.groups_outlined,
        caption: 'Посещаемость',
        title: 'Сотрудники',
        subtitle: _selected.isEmpty
            ? 'Все сотрудники'
            : 'Выбрано: ${_selected.length}',
        trailing: _selected.isEmpty
            ? null
            : TextButton(
                onPressed: () => setState(_selected.clear),
                child: const Text('Сбросить'),
              ),
      ),
      scrollable: false,
      bodyPadding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Поиск по имени или должности',
                prefixIcon: const AppIcon(Icons.search_rounded),
                isDense: true,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Text(
                      'Никого не найдено',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final e = list[i];
                      final checked = _selected.contains(e.key);
                      return CheckboxListTile.adaptive(
                        value: checked,
                        onChanged: (_) => setState(() {
                          checked
                              ? _selected.remove(e.key)
                              : _selected.add(e.key);
                        }),
                        secondary: CircleAvatar(
                          radius: 18,
                          backgroundColor: scheme.secondaryContainer,
                          child: Text(
                            initialsOf(e.name),
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        title: Text(e.name),
                        subtitle: e.subtitle.isEmpty
                            ? null
                            : Text(
                                e.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                      );
                    },
                  ),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: _selected.isEmpty
            ? 'Показать всех'
            : 'Показать (${_selected.length})',
        onPrimary: () => Navigator.of(context).pop(_selected),
      ),
    );
  }
}
