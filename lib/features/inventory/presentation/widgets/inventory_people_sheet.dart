import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../domain/inventory_logic.dart';
import '../../domain/inventory_models.dart';
import '../inventory_ui.dart';

Future<InventoryPerson?> pickInventoryPerson(
  BuildContext context, {
  required String title,
  required List<InventoryPerson> people,
  String? subtitle,
  int? selectedId,
}) => showAppSearchSheet<InventoryPerson>(
  context: context,
  title: title,
  subtitle: subtitle,
  icon: Icons.person_outline_rounded,
  searchHint: 'Имя, должность или почта',
  emptyText: 'Никого не нашли',
  search: (query) => searchInventoryPeople(people, query),
  itemBuilder: (_, person, onTap) => _PersonTile(
    key: ValueKey(person.id),
    person: person,
    selected: person.id == selectedId,
    onTap: onTap,
  ),
);

class _PersonTile extends StatelessWidget {
  const _PersonTile({
    super.key,
    required this.person,
    required this.selected,
    required this.onTap,
  });

  final InventoryPerson person;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.invScheme;
    final position = person.position.trim();
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: InventoryAvatar(person: person),
      title: Text(
        person.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
      subtitle: position.isEmpty
          ? null
          : Text(
              position,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
            ),
      trailing: selected
          ? AppIcon(Icons.check_rounded, color: scheme.primary)
          : null,
      onTap: onTap,
    );
  }
}
