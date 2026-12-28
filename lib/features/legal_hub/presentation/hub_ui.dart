import 'package:flutter/material.dart';

import '../../../core/text/keyboard_layout.dart';
import '../../../core/auth/org_roles.dart';
import '../../../core/widgets/adaptive_pickers.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_search_sheet.dart';
import '../../../core/widgets/app_sheet.dart';
import '../domain/hub_layout.dart';
import '../domain/hub_logic.dart';
import '../domain/hub_models.dart';

const hubGray = Color(0xFF64748B);
const hubRed = Color(0xFFDC2626);
const hubAmber = Color(0xFFB45309);
const hubGreen = Color(0xFF15803D);
const hubBlue = Color(0xFF2563EB);

const _columnColors = {
  'todo': hubGray,
  'progress': hubBlue,
  'waitClient': hubAmber,
  'waitGov': hubAmber,
  'hold': hubGray,
  'associate': Color(0xFF7C3AED),
  'partner': Color(0xFF7C3AED),
  'changes': hubRed,
  'done': hubGreen,
  'completed': hubGreen,
};

const hubPriorityColors = {
  HubPriority.high: hubRed,
  HubPriority.normal: hubBlue,
  HubPriority.low: hubGray,
};

const hubStageColors = {
  HubStage.todo: hubGray,
  HubStage.progress: hubBlue,
  HubStage.wait: hubAmber,
  HubStage.review: Color(0xFF7C3AED),
  HubStage.changes: hubRed,
  HubStage.done: hubGreen,
};

Color hubColumnColor(String column) =>
    _columnColors[column] ?? const Color(0xFF4F46E5);

String hubInitials(String name) => [
  for (final part
      in name
          .trim()
          .split(RegExp(r'\s+'))
          .where((part) => part.isNotEmpty)
          .take(2))
    part.characters.first.toUpperCase(),
].join();

class HubAvatar extends StatelessWidget {
  const HubAvatar({super.key, required this.id, required this.name, this.size});

  final int id;
  final String name;
  final double? size;

  @override
  Widget build(BuildContext context) => AppAvatar(
    initials: hubInitials(name),
    hue: (id * 47) % 360,
    size: size ?? 36,
  );
}

class HubPanel extends StatelessWidget {
  const HubPanel({super.key, required this.child, this.onTap, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: padding ?? const EdgeInsets.all(12),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: scheme.onSurface),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class HubTiles extends StatelessWidget {
  const HubTiles(this.tiles, {super.key});

  final List<(String, int, Color?)> tiles;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? 4 : 2;
        final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, value, color) in tiles)
              Container(
                width: width,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Expanded(child: AppHint(label)),
                    const SizedBox(width: 8),
                    Text(
                      '$value',
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: color == null || value == 0
                            ? scheme.onSurface
                            : context.readableInk(color),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

const hubFolderColors = {
  HubFolderColor.slate: hubGray,
  HubFolderColor.ink: Color(0xFF334155),
  HubFolderColor.accent: hubBlue,
  HubFolderColor.warning: hubAmber,
  HubFolderColor.success: hubGreen,
  HubFolderColor.error: hubRed,
};

Future<HubMatter?> pickHubMatter(
  BuildContext context,
  List<HubMatter> matters,
) => showAppSearchSheet<HubMatter>(
  context: context,
  title: 'Проект',
  icon: Icons.work_outline_rounded,
  searchHint: 'Проект или клиент',
  emptyText: 'Проектов не нашли',
  search: (query) {
    final words = normalizeOrgRoleKey(query).split(' ');
    return [
      for (final matter in matters)
        if (words.every(normalizeOrgRoleKey(matter.label).contains)) matter,
    ];
  },
  itemBuilder: (context, matter, onTap) => ListTile(
    key: ValueKey('hub-matter-${matter.id}'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    title: Text(
      matter.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
    ),
    subtitle: matter.client.isEmpty ? null : AppHint(matter.client),
    onTap: onTap,
  ),
);

List<HubPerson> searchHubPeople(List<HubPerson> people, String query) {
  final words = normalizeOrgRoleKey(query).split(' ');
  return [
    for (final person in people)
      if (words.every(
        normalizeOrgRoleKey('${person.name} ${person.email}').contains,
      ))
        person,
  ];
}

Future<HubPerson?> pickHubPerson(
  BuildContext context, {
  required String title,
  required List<HubPerson> people,
  String? subtitle,
}) => showAppSearchSheet<HubPerson>(
  context: context,
  title: title,
  subtitle: subtitle,
  icon: Icons.person_outline_rounded,
  searchHint: 'Имя сотрудника',
  emptyText: 'Никого не нашли',
  search: (query) => searchHubPeople(people, query),
  itemBuilder: (context, person, onTap) => ListTile(
    key: ValueKey('hub-person-${person.id}'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    leading: HubAvatar(id: person.id, name: person.name),
    title: Text(
      hubPersonName(person.id, const [], known: person.name),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
    ),
    onTap: onTap,
  ),
);

Future<List<HubPerson>?> pickHubPeople(
  BuildContext context, {
  required String title,
  required List<HubPerson> people,
  required List<HubPerson> selected,
  bool required = false,
}) => showAppSheet<List<HubPerson>>(
  context: context,
  expand: true,
  builder: (_) => _PeopleSheet(
    title: title,
    people: people,
    selected: selected,
    required: required,
  ),
);

class _PeopleSheet extends StatefulWidget {
  const _PeopleSheet({
    required this.title,
    required this.people,
    required this.selected,
    required this.required,
  });

  final String title;
  final List<HubPerson> people;
  final List<HubPerson> selected;
  final bool required;

  @override
  State<_PeopleSheet> createState() => _PeopleSheetState();
}

class _PeopleSheetState extends State<_PeopleSheet> {
  final _search = TextEditingController();
  late final _all = [
    for (final person in widget.selected)
      if (!widget.people.any((known) => known.id == person.id)) person,
    ...widget.people,
  ];
  late List<HubPerson> _selected = widget.selected;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(HubPerson person) => setState(() {
    final without = [
      for (final row in _selected)
        if (row.id != person.id) row,
    ];
    _selected = without.length < _selected.length
        ? without
        : [..._selected, person];
  });

  @override
  Widget build(BuildContext context) {
    final people = searchAnyLayout(
      _search.text,
      (query) => searchHubPeople(_all, query),
    );
    final full = _selected.length >= hubPeopleLimit;
    return AppSheetLayout(
      scrollable: false,
      bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      header: AppSheetHeader(
        icon: Icons.group_outlined,
        title: widget.title,
        subtitle: full
            ? 'Выбрано максимум: $hubPeopleLimit'
            : 'Выбрано: ${_selected.length}',
      ),
      body: Column(
        children: [
          AppSearchField(
            controller: _search,
            hint: 'Имя сотрудника',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: people.isEmpty
                ? const Center(child: AppHint('Никого не нашли'))
                : ListView.builder(
                    itemCount: people.length,
                    itemBuilder: (context, index) {
                      final person = people[index];
                      final checked = _selected.any(
                        (row) => row.id == person.id,
                      );
                      return CheckboxListTile.adaptive(
                        key: ValueKey('hub-person-${person.id}'),
                        value: checked,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                        ),
                        onChanged: full && !checked
                            ? null
                            : (_) => _toggle(person),
                        secondary: HubAvatar(id: person.id, name: person.name),
                        title: Text(
                          hubPersonName(
                            person.id,
                            const [],
                            known: person.name,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Готово',
        onPrimary: widget.required && _selected.isEmpty
            ? null
            : () => Navigator.pop(context, _selected),
        secondaryLabel: 'Отмена',
      ),
    );
  }
}

Future<HubPriority?> pickHubPriority(
  BuildContext context,
  HubPriority current,
) => showAppActionSheet<HubPriority>(
  context: context,
  title: 'Приоритет',
  caption: '',
  icon: Icons.flag_outlined,
  actions: [
    for (final priority in HubPriority.values)
      AppSheetActionItem(
        value: priority,
        icon: Icons.flag_outlined,
        label: priority.label,
        selected: priority == current,
      ),
  ],
);

Future<DateTime?> pickHubDate(
  BuildContext context,
  DateTime? current, {
  String? title,
}) {
  final now = DateTime.now();
  return showAppDatePicker(
    context: context,
    initialDate: current ?? now,
    firstDate: DateTime(now.year - 5),
    lastDate: DateTime(now.year + 10, 12, 31),
    helpText: title,
  );
}
