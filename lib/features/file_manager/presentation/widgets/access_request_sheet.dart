import 'package:flutter/material.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';

class AccessRequestSheet extends StatefulWidget {
  const AccessRequestSheet({
    super.key,
    required this.repository,
    required this.matters,
  });

  final MattersRepository repository;
  final List<FilesMatter> matters;

  @override
  State<AccessRequestSheet> createState() => _AccessRequestSheetState();
}

class _AccessRequestSheetState extends State<AccessRequestSheet> {
  final _reason = TextEditingController();
  FilesMatter? _matter;
  FileLevel _level = FileLevel.read;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final matter = await showAppSearchSheet<FilesMatter>(
      context: context,
      title: 'Дело',
      icon: Icons.work_outline_rounded,
      searchHint: 'Дело, код или клиент',
      emptyText: 'Дел не нашли',
      search: (query) => [
        for (final matter in widget.matters)
          if (query.trim().isEmpty ||
              fileMatches(
                '${matter.clientName} ${matter.name} ${matter.code}',
                query.trim(),
              ))
            matter,
      ],
      itemBuilder: (context, matter, onTap) => ListTile(
        key: ValueKey('request-matter-${matter.id}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        title: Text(matter.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: matter.clientName.isEmpty ? null : AppHint(matter.clientName),
        onTap: onTap,
      ),
    );
    if (matter != null && mounted) {
      setState(() {
        _matter = matter;
        _error = null;
      });
    }
  }

  Future<void> _send() async {
    final matter = _matter;
    if (matter == null) {
      setState(() => _error = 'Выберите дело');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.requestAccess(
        matter.id,
        _level,
        _reason.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = userErrorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: const AppSheetHeader(
      icon: Icons.lock_open_rounded,
      title: 'Запрос доступа к делу',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?) AppErrorBanner(error),
        AppLabeledField(
          label: 'Дело',
          required: true,
          child: AppPickerField(
            value: _matter?.name,
            placeholder: 'Выберите дело',
            onTap: _pick,
          ),
        ),
        AppLabeledField(
          label: 'Нужный доступ',
          child: AppSegmentedControl<FileLevel>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: FileLevel.read, label: Text('Просмотр')),
              ButtonSegment(
                value: FileLevel.edit,
                label: Text('Редактирование'),
              ),
            ],
            selected: {_level},
            onSelectionChanged: (value) => setState(() => _level = value.first),
          ),
        ),
        AppLabeledField(
          label: 'Обоснование',
          child: AppTextField(
            controller: _reason,
            hint: 'Например: подключили к сделке, нужно подготовить документы',
            lines: 3,
            maxLength: 2000,
          ),
        ),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Отправить',
      busy: _busy,
      onPrimary: _send,
      secondaryLabel: 'Отмена',
    ),
  );
}
