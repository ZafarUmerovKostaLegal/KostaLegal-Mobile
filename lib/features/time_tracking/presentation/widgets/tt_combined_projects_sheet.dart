import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/tt_invoice_logic.dart';
import '../tt_report_ui.dart';

typedef CombinedProjectsChoice = ({List<String> ids, bool confirmedPeriod});

Future<CombinedProjectsChoice?> pickCombinedProjects(
  BuildContext context, {
  required TtInvoiceDirectory directory,
  required List<TtInvoiceProject> projects,
  required List<TtPartnerConfirmation> confirmed,
  required List<String> selected,
}) => showAppSheet<CombinedProjectsChoice>(
  context: context,
  expand: true,
  builder: (_) => _ProjectsSheet(
    directory: directory,
    projects: projects,
    confirmed: confirmed,
    selected: selected,
  ),
);

class _ProjectsSheet extends StatefulWidget {
  const _ProjectsSheet({
    required this.directory,
    required this.projects,
    required this.confirmed,
    required this.selected,
  });

  final TtInvoiceDirectory directory;
  final List<TtInvoiceProject> projects;
  final List<TtPartnerConfirmation> confirmed;
  final List<String> selected;

  @override
  State<_ProjectsSheet> createState() => _ProjectsSheetState();
}

class _ProjectsSheetState extends State<_ProjectsSheet> {
  final _query = TextEditingController();
  late final _picked = {...widget.selected};
  late final _signed = {
    for (final project in widget.projects)
      project.id: ?ttLatestConfirmed(widget.confirmed, project.id),
  };
  bool _onlySigned = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  String _client(TtInvoiceProject project) =>
      widget.directory.client(project.clientId)?.name ?? '';

  List<TtInvoiceProject> get _rows {
    final needle = _query.text.trim().toLowerCase();
    return [
      for (final project in widget.projects)
        if ((!_onlySigned || _signed.containsKey(project.id)) &&
            '${project.name} ${project.code} ${_client(project)}'
                .toLowerCase()
                .contains(needle))
          project,
    ];
  }

  void _done() => Navigator.of(context).pop((
    ids: _picked.toList(),
    confirmedPeriod: _onlySigned && _picked.isNotEmpty,
  ));

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return AppSheetLayout(
      scrollable: false,
      bodyPadding: EdgeInsets.zero,
      header: AppSheetHeader(
        icon: Icons.folder_copy_outlined,
        title: 'Проекты',
        subtitle: 'Выбрано: ${_picked.length}',
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: AppSearchField(
              controller: _query,
              hint: 'Проект или клиент',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: SizedBox(
              width: double.infinity,
              child: AppSegmentedControl<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Все')),
                  ButtonSegment(value: true, label: Text('Подписанные')),
                ],
                selected: {_onlySigned},
                onSelectionChanged: (value) =>
                    setState(() => _onlySigned = value.first),
              ),
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? const SingleChildScrollView(
                    child: AppEmptyState(
                      icon: Icons.folder_off_outlined,
                      title: 'Проекты не найдены',
                      text: 'Измените запрос или покажите все проекты',
                    ),
                  )
                : ListView.builder(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    itemCount: rows.length,
                    itemBuilder: (_, i) => _row(rows[i]),
                  ),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Готово',
        onPrimary: _done,
        onSecondary: () => Navigator.of(context).pop(),
      ),
    );
  }

  Widget _row(TtInvoiceProject project) {
    final signed = _signed[project.id];
    final hint = [
      _client(project),
      project.currency,
      if (signed != null)
        'подписан ${ttPeriodLabel(signed.dateFrom, signed.dateTo)}',
    ].where((s) => s.isNotEmpty).join(' · ');
    return CheckboxListTile.adaptive(
      key: ValueKey(project.id),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      value: _picked.contains(project.id),
      onChanged: (value) => setState(
        () => value ?? false
            ? _picked.add(project.id)
            : _picked.remove(project.id),
      ),
      title: Text(
        project.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      subtitle: AppHint(hint),
    );
  }
}
