import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/app_chip_strip.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_toolbar_scaffold.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../../domain/files_admin_repository.dart';
import '../files_ui.dart';

const filesAdminRoute = 'files-admin';

Future<void> openFilesPage(BuildContext context, Widget page) =>
    Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: filesAdminRoute),
        builder: (_) => page,
      ),
    );

String shortDay(DateTime? day) =>
    day == null ? '' : DateFormat('d MMM y', 'ru').format(day);

String termsLabel(RuleTerms terms) {
  final now = DateTime.now();
  return joinFacts([
    if (terms.suspended(now)) 'отключён по ${shortDay(terms.suspendedUntil)}',
    if (terms.until != null)
      terms.expired(now)
          ? 'истёк ${shortDay(terms.until)}'
          : 'по ${shortDay(terms.until)}',
    terms.note,
  ]);
}

Color matterLevelColor(FileLevel level) => switch (level) {
  FileLevel.none => filesGray,
  FileLevel.read => filesBlue,
  FileLevel.edit => filesGreen,
  FileLevel.manage => const Color(0xFF7C3AED),
  FileLevel.deny => filesRed,
};

String matterLevelLabel(FileLevel level) => switch (level) {
  FileLevel.edit => 'Изменение',
  FileLevel.deny => 'Стена',
  _ => level.label,
};

IconData matterLevelIcon(FileLevel level) => switch (level) {
  FileLevel.none => Icons.remove_rounded,
  FileLevel.read => Icons.visibility_outlined,
  FileLevel.edit => Icons.edit_outlined,
  FileLevel.manage => Icons.shield_outlined,
  FileLevel.deny => Icons.block_rounded,
};

Color shareColor(ShareLevel level) => switch (level) {
  ShareLevel.own || ShareLevel.none => filesGray,
  ShareLevel.read => filesBlue,
  ShareLevel.edit || ShareLevel.owner => filesGreen,
  ShareLevel.deny => filesRed,
  ShareLevel.partner => const Color(0xFF7C3AED),
};

IconData shareIcon(ShareLevel level) => switch (level) {
  ShareLevel.own => Icons.person_outline_rounded,
  ShareLevel.read => Icons.visibility_outlined,
  ShareLevel.edit => Icons.edit_outlined,
  ShareLevel.deny => Icons.block_rounded,
  ShareLevel.none => Icons.remove_rounded,
  ShareLevel.owner => Icons.person_rounded,
  ShareLevel.partner => Icons.shield_outlined,
};

class FilesScaffold extends StatelessWidget {
  const FilesScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.toolbar,
  });

  final String title;
  final List<Widget> actions;
  final Widget child;
  final AppToolbarRow? toolbar;

  @override
  Widget build(BuildContext context) {
    final appBar = AppBar(title: Text(title), actions: actions);
    final toolbar = this.toolbar;
    final body = SafeArea(
      top: false,
      bottom: toolbar == null,
      child: ResponsivePageBody(edgeToEdge: true, child: child),
    );
    return toolbar == null
        ? Scaffold(appBar: appBar, body: body)
        : AppToolbarScaffold(appBar: appBar, toolbar: toolbar, body: body);
  }
}

class ChoiceStrip<T> extends StatelessWidget {
  const ChoiceStrip({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.gutter = false,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) label;
  final ValueChanged<T> onSelected;
  final bool gutter;

  @override
  Widget build(BuildContext context) => AppChipStrip(
    padding: gutter ? null : EdgeInsets.zero,
    children: [
      for (final value in values)
        ChoiceChip(
          label: Text(label(value)),
          selected: value == selected,
          onSelected: (_) => onSelected(value),
        ),
    ],
  );
}

class CountTile {
  const CountTile(
    this.value,
    this.label, {
    this.sub = '',
    this.color,
    this.onTap,
  });

  final String value;
  final String label;
  final String sub;
  final Color? color;
  final VoidCallback? onTap;
}

class CountGrid extends StatelessWidget {
  const CountGrid(this.tiles, {super.key});

  final List<CountTile> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
      final columns = (constraints.maxWidth / (150 * scale)).floor().clamp(
        1,
        4,
      );
      final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tile in tiles) SizedBox(width: width, child: _Count(tile)),
        ],
      );
    },
  );
}

class _Count extends StatelessWidget {
  const _Count(this.tile);

  final CountTile tile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: tile.onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tile.value,
                  style: TextStyle(
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: tile.color == null
                        ? scheme.onSurface
                        : context.readableInk(tile.color!),
                  ),
                ),
                const SizedBox(height: 2),
                AppHint(tile.label),
                if (tile.sub.isNotEmpty) AppHint(tile.sub),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class NoticeCard extends StatelessWidget {
  const NoticeCard({
    super.key,
    required this.text,
    this.icon = Icons.info_outline_rounded,
    this.color = filesBlue,
    this.onTap,
  });

  final String text;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              AppIcon(icon, size: 19, color: context.readableInk(color)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(fontSize: 13, height: 1.35),
                ),
              ),
              if (onTap != null)
                const AppIcon(Icons.chevron_right_rounded, size: 18),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<StaffPerson?> pickStaff(
  BuildContext context,
  FilesAccessRepository access, {
  Set<int> without = const {},
  String title = 'Сотрудник',
}) async {
  final List<StaffPerson> people;
  try {
    people = await access.staff();
  } catch (e) {
    if (context.mounted) context.showAppMessage(userErrorText(e));
    return null;
  }
  if (!context.mounted) return null;
  final rest = [
    for (final person in people)
      if (!without.contains(person.id)) person,
  ]..sort((a, b) => compareFileNames(a.name, b.name));
  return showAppSearchSheet<StaffPerson>(
    context: context,
    title: title,
    icon: Icons.person_add_alt_1_outlined,
    searchHint: 'Имя или должность',
    emptyText: 'Никого не нашли',
    search: (query) => [
      for (final person in rest)
        if (query.trim().isEmpty ||
            fileMatches('${person.name} ${person.position}', query.trim()))
          person,
    ],
    itemBuilder: (context, person, onTap) => ListTile(
      key: ValueKey('staff-${person.id}'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(person.name),
      subtitle: person.position.isEmpty ? null : AppHint(person.position),
      onTap: onTap,
    ),
  );
}

Future<FilesMatter?> pickMatter(
  BuildContext context,
  List<FilesMatter> matters, {
  String title = 'Дело',
}) => showAppSearchSheet<FilesMatter>(
  context: context,
  title: title,
  icon: Icons.work_outline_rounded,
  searchHint: 'Дело, код или клиент',
  emptyText: 'Дел не нашли',
  search: (query) => [
    for (final matter in matters)
      if (query.trim().isEmpty ||
          fileMatches(
            '${matter.clientName} ${matter.name} ${matter.code}',
            query.trim(),
          ))
        matter,
  ],
  itemBuilder: (context, matter, onTap) => ListTile(
    key: ValueKey('pick-matter-${matter.id}'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    title: Text(matter.name, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: AppHint(joinFacts([matter.code, matter.clientName])),
    onTap: onTap,
  ),
);

class ShareBar extends StatelessWidget {
  const ShareBar({
    super.key,
    required this.label,
    required this.value,
    required this.total,
    this.text,
  });

  final String label;
  final int value;
  final int total;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  text ?? '$value',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 6,
                value: total <= 0 ? 0 : (value / total).clamp(0, 1),
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
