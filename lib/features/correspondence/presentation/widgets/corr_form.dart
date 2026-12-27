import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/corr_logic.dart';
import '../../domain/corr_models.dart';
import '../../domain/corr_repository.dart';
import '../bloc/corr_list_cubit.dart';
import '../../../../core/files/file_device.dart';
import '../corr_ui.dart';

class CorrForm extends StatefulWidget {
  const CorrForm({
    super.key,
    required this.kind,
    required this.repository,
    required this.device,
    required this.onSave,
  });

  final CorrFormKind kind;
  final CorrRepository repository;
  final FileDevice device;
  final Future<CorrCreated> Function(CorrDraft draft) onSave;

  @override
  State<CorrForm> createState() => _CorrFormState();
}

class _CorrFormState extends State<CorrForm> {
  final _counterparty = TextEditingController();
  final _subject = TextEditingController();
  final _note = TextEditingController();
  CorrPerson? _partner;
  CorrDocType _type = CorrDocType.letter;
  List<CorrLocalFile> _files = const [];
  String? _error;
  bool _busy = false;

  CorrFormKind get _kind => widget.kind;

  @override
  void dispose() {
    _counterparty.dispose();
    _subject.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _addFiles() async {
    if (_busy) return;
    final picked = await pickCorrFiles(context, widget.device, several: true);
    if (!mounted) return;
    setState(() {
      _error = picked.error;
      _files = [..._files, ...picked.files];
    });
  }

  Future<void> _pickType() async {
    final type = await showAppActionSheet<CorrDocType>(
      context: context,
      title: 'Тип документа',
      icon: Icons.description_outlined,
      actions: [
        for (final type in CorrDocType.selectable)
          AppSheetActionItem(
            value: type,
            icon: Icons.description_outlined,
            label: type.label,
            selected: type == _type,
          ),
      ],
    );
    if (type != null && mounted) setState(() => _type = type);
  }

  Future<void> _save() async {
    final draft = CorrDraft(
      counterparty: _counterparty.text,
      subject: _subject.text,
      type: _type,
      note: _note.text,
      partner: _partner,
      files: _files,
    );
    final problem = corrDraftProblem(draft, _kind);
    setState(() {
      _error = problem;
      _busy = problem == null;
    });
    if (problem != null) return;
    final result = await widget.onSave(draft);
    if (!mounted) return;
    if (result.document != null) {
      Navigator.pop(context, result);
      return;
    }
    setState(() {
      _busy = false;
      _error = result.error;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AppSheetLayout(
      bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      header: AppSheetHeader(
        icon: _kind == CorrFormKind.incoming
            ? Icons.inbox_outlined
            : Icons.send_outlined,
        title: _kind.title,
        subtitle: switch (_kind) {
          CorrFormKind.incoming =>
            'Письмо получит номер, партнёр — уведомление',
          CorrFormKind.outgoing => 'Готовый документ сразу получит номер',
          CorrFormKind.review => 'Номер появится, когда партнёр подтвердит',
        },
      ),
      body: IgnorePointer(ignoring: _busy, child: _fields(context)),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error case final error?) AppErrorBanner(error),
          AppSheetFooterButtons(
            primaryLabel: _kind == CorrFormKind.review
                ? 'Отправить'
                : 'Сохранить',
            onPrimary: _save,
            busy: _busy,
          ),
        ],
      ),
    ),
  );

  Widget _fields(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_kind.needsPartner)
        AppLabeledField(
          label: 'Партнёр',
          required: true,
          child: CorrPersonField(
            title: 'Партнёр',
            placeholder: 'Выберите партнёра',
            value: _partner,
            load: widget.repository.partners,
            onChanged: (person) => setState(() => _partner = person),
          ),
        ),
      AppLabeledField(
        label: corrCounterpartyLabel(_kind.direction),
        required: true,
        child: AppTextField(
          key: const ValueKey('corr-counterparty'),
          controller: _counterparty,
          hint: 'Например, ООО «Ромашка»',
          maxLength: 500,
        ),
      ),
      AppLabeledField(
        label: 'Тема',
        required: true,
        child: AppTextField(
          key: const ValueKey('corr-subject'),
          controller: _subject,
          hint: 'Кратко о содержании',
          maxLength: 500,
        ),
      ),
      AppLabeledField(
        label: 'Тип документа',
        child: AppPickerField(
          value: _type.label,
          placeholder: 'Выберите тип',
          onTap: _pickType,
        ),
      ),
      AppLabeledField(
        label: 'Комментарий',
        child: AppTextField(
          key: const ValueKey('corr-note'),
          controller: _note,
          hint: 'Необязательно',
          lines: 2,
          maxLength: corrCommentLimit,
        ),
      ),
      AppLabeledField(
        label: _kind == CorrFormKind.incoming
            ? 'Скан или фото документа'
            : 'Файлы',
        required: _kind.needsFile,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, file) in _files.indexed) _file(index, file),
            AppPickerField(
              value: null,
              placeholder: 'Добавить файл',
              leading: Icons.attach_file_rounded,
              icon: Icons.add_rounded,
              onTap: _addFiles,
            ),
          ],
        ),
      ),
    ],
  );

  Widget _file(int index, CorrLocalFile file) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(
            file.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 8),
        AppHint(corrSize(file.size)),
        IconButton(
          tooltip: 'Убрать файл',
          onPressed: () => setState(
            () => _files = [
              for (final (i, row) in _files.indexed)
                if (i != index) row,
            ],
          ),
          icon: const AppIcon(Icons.close_rounded, size: 18),
        ),
      ],
    ),
  );
}
