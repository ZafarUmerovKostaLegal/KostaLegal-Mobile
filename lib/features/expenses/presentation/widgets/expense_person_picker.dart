import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../domain/entities/expense.dart';

Future<ExpensePerson?> showExpensePersonPicker(
  BuildContext context,
  String title,
  List<ExpensePerson> people,
) => showAppSearchSheet<ExpensePerson>(
  context: context,
  title: title,
  icon: Icons.person_outline_rounded,
  searchHint: 'Имя или почта',
  emptyText: 'Никого не нашли',
  search: (query) => [
    for (final p in people)
      if ('${p.name} ${p.email ?? ''}'.toLowerCase().contains(
        query.trim().toLowerCase(),
      ))
        p,
  ],
  itemBuilder: (context, person, onTap) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    title: Text(person.name),
    subtitle: person.email == null ? null : AppHint(person.email!),
    onTap: onTap,
  ),
);
