import 'package:flutter/material.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_search_sheet.dart';
import '../domain/corr_logic.dart';
import '../domain/corr_models.dart';
import '../../../core/files/file_device.dart';

const _statusColors = {
  CorrStatus.draft: Color(0xFF64748B),
  CorrStatus.pendingReview: Color(0xFFB45309),
  CorrStatus.rejected: Color(0xFFDC2626),
  CorrStatus.fresh: Color(0xFF2563EB),
  CorrStatus.received: Color(0xFF0F766E),
  CorrStatus.progress: Color(0xFF4F46E5),
  CorrStatus.approval: Color(0xFFB45309),
  CorrStatus.awaitingSignature: Color(0xFF7C3AED),
  CorrStatus.done: Color(0xFF15803D),
};

class CorrStatusTag extends StatelessWidget {
  const CorrStatusTag(this.status, {super.key});

  final CorrStatus status;

  @override
  Widget build(BuildContext context) =>
      AppTag(label: status.label, color: _statusColors[status]!, dot: true);
}

Future<CorrPerson?> pickCorrPerson(
  BuildContext context, {
  required String title,
  required List<CorrPerson> people,
}) => showAppSearchSheet<CorrPerson>(
  context: context,
  title: title,
  icon: Icons.person_outline_rounded,
  searchHint: 'Имя или должность',
  emptyText: 'Никого не нашли',
  search: (query) => searchCorrPeople(people, query),
  itemBuilder: (context, person, onTap) => ListTile(
    key: ValueKey('corr-person-${person.id}'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    title: Text(
      person.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
    ),
    subtitle: person.position.isEmpty ? null : AppHint(person.position),
    onTap: onTap,
  ),
);

class CorrPersonField extends StatefulWidget {
  const CorrPersonField({
    super.key,
    required this.title,
    required this.placeholder,
    required this.value,
    required this.load,
    required this.onChanged,
    this.clearable = false,
  });

  final String title;
  final String placeholder;
  final CorrPerson? value;
  final Future<List<CorrPerson>> Function() load;
  final ValueChanged<CorrPerson?> onChanged;
  final bool clearable;

  @override
  State<CorrPersonField> createState() => _CorrPersonFieldState();
}

class _CorrPersonFieldState extends State<CorrPersonField> {
  List<CorrPerson>? _people;
  String? _error;
  bool _busy = false;

  Future<void> _pick() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _people ??= await widget.load();
    } catch (e) {
      _error = userErrorText(e);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    final people = _people;
    if (people == null) return;
    final picked = await pickCorrPerson(
      context,
      title: widget.title,
      people: people,
    );
    if (picked != null && mounted) widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppPickerField(
        value: _busy ? null : widget.value?.name,
        placeholder: _busy ? 'Загрузка…' : widget.placeholder,
        onTap: _pick,
        onClear: widget.clearable ? () => widget.onChanged(null) : null,
      ),
      if (_error case final error?)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: AppHint(error, error: true),
        ),
    ],
  );
}

Future<PickedFiles> pickCorrFiles(
  BuildContext context,
  FileDevice device, {
  bool several = false,
  bool signed = false,
}) => pickLocalFiles(
  context,
  device,
  title: signed ? 'Подписанный скан' : 'Добавить файл',
  several: several,
  extensions: signed ? corrSignedExtensions : null,
  problem: (file) => corrFileProblem(file, signed: signed),
);
