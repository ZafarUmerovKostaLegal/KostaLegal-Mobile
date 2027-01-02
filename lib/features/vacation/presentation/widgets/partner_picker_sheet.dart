import 'package:flutter/material.dart';

import '../../../../core/text/keyboard_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/utils/vacation_logic.dart';
import '../vacation_ui.dart';

Future<VacationPartner?> showPartnerPicker(
  BuildContext context, {
  required List<VacationPartner> partners,
  VacationPartner? selected,
}) => showAppSheet<VacationPartner>(
  context: context,
  expand: true,
  builder: (_) => _PartnerPicker(partners: partners, selected: selected),
);

class _PartnerPicker extends StatefulWidget {
  const _PartnerPicker({required this.partners, this.selected});

  final List<VacationPartner> partners;
  final VacationPartner? selected;

  @override
  State<_PartnerPicker> createState() => _PartnerPickerState();
}

class _PartnerPickerState extends State<_PartnerPicker> {
  String _query = '';

  Widget _group(String title, List<VacationPartner> people) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
          child: AppHint(title),
        ),
        Material(
          color: Theme.of(
            context,
          ).colorScheme.onSurface.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (index, person) in people.indexed) ...[
                if (index > 0) const Divider(height: 1, indent: 66),
                _PartnerRow(
                  person,
                  selected: person.userId == widget.selected?.userId,
                  onTap: () => Navigator.of(context).pop(person),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final variants = searchVariants(_query);
    final managing = <VacationPartner>[];
    final others = <VacationPartner>[];
    for (final person in widget.partners) {
      if (!matchesSearch('${person.name} ${person.email ?? ''}', variants)) {
        continue;
      }
      (isVacationManagingPartner(person.email) ? managing : others).add(person);
    }
    return AppSheetLayout(
      scrollable: false,
      bodyPadding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
      header: AppSheetHeader(
        icon: Icons.supervisor_account_outlined,
        title: 'Курирующий партнёр',
        subtitle: 'Кто согласует заявку',
        onClose: () => Navigator.of(context).maybePop(),
      ),
      body: Column(
        children: [
          AppSearchField(
            hint: 'Поиск партнёра',
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: managing.isEmpty && others.isEmpty
                ? const SingleChildScrollView(
                    child: VacationMessage(
                      icon: Icons.person_search_outlined,
                      title: 'Никого не нашли',
                    ),
                  )
                : ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      if (managing.isNotEmpty)
                        _group('Утверждает сразу', managing),
                      if (others.isNotEmpty)
                        _group('Согласуют до управляющего партнёра', others),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _PartnerRow extends StatelessWidget {
  const _PartnerRow(this.person, {required this.selected, required this.onTap});

  final VacationPartner person;
  final bool selected;
  final VoidCallback onTap;

  String get _role {
    if (isVacationManagingPartner(person.email)) return 'Управляющий партнёр';
    final position = person.position?.trim() ?? '';
    if (position.toLowerCase() == 'partner') return 'Партнёр';
    return position.isEmpty ? person.email ?? 'Партнёр' : position;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          color: selected ? scheme.primary.withValues(alpha: 0.08) : null,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              VacationAvatar(name: person.name, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.25,
                        letterSpacing: -0.3,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        letterSpacing: -0.1,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 10),
                AppIcon(
                  Icons.check_circle_rounded,
                  size: 24,
                  color: scheme.primary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
