import 'package:flutter/material.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/corr_letter.dart';
import '../../domain/corr_logic.dart';
import '../../domain/corr_repository.dart';
import '../bloc/corr_list_cubit.dart';
import '../../../../core/files/file_device.dart';

class CorrLetterPage extends StatefulWidget {
  const CorrLetterPage({
    super.key,
    required this.repository,
    required this.device,
    required this.onSave,
  });

  final CorrRepository repository;
  final FileDevice device;
  final Future<CorrCreated> Function(CorrLetter letter, {String? draftId})
  onSave;

  @override
  State<CorrLetterPage> createState() => _CorrLetterPageState();
}

class _CorrLetterPageState extends State<CorrLetterPage> {
  final _recipient = TextEditingController();
  final _address = TextEditingController();
  final _attention = TextEditingController();
  final _subject = TextEditingController();
  final _text = TextEditingController();
  final _signatory = TextEditingController(text: corrSignatories.first);
  final _position = TextEditingController(text: 'Партнёр');
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  String? _draftId;
  String? _error;
  bool _busy = false;
  bool _saving = false;
  bool _downloaded = false;

  List<TextEditingController> get _controllers => [
    _recipient,
    _address,
    _attention,
    _subject,
    _text,
    _signatory,
    _position,
  ];

  bool get _dirty => [
    _recipient,
    _address,
    _attention,
    _subject,
    _text,
  ].any((controller) => controller.text.trim().isNotEmpty);

  CorrLetter get _letter => CorrLetter(
    recipient: _recipient.text,
    address: _address.text,
    attention: _attention.text,
    subject: _subject.text,
    text: _text.text,
    date: _date,
    signatory: _signatory.text,
    position: _position.text,
  );

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _close() async {
    if (_busy) return;
    if (_dirty) {
      final leave = await showAppConfirmSheet(
        context: context,
        title: 'Закрыть письмо?',
        message: _draftId == null
            ? 'Введённый текст пропадёт.'
            : 'Черновик останется в списке, но без файла письма.',
        confirmLabel: 'Закрыть',
        cancelLabel: 'Остаться',
        danger: true,
      );
      if (!leave) return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickDate() async {
    final date = await showAppDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(_date.year + 5, 12, 31),
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  Future<void> _pickSignatory() async {
    final name = await showAppActionSheet<String>(
      context: context,
      title: 'Кто подписывает',
      icon: Icons.person_outline_rounded,
      actions: [
        for (final name in corrSignatories)
          AppSheetActionItem(
            value: name,
            icon: Icons.person_outline_rounded,
            label: name,
            selected: name == _signatory.text.trim(),
          ),
      ],
    );
    if (name != null && mounted) _signatory.text = name;
  }

  bool _start({required bool saving}) {
    if (_busy) return false;
    final problem = corrLetterProblem(_letter);
    setState(() {
      _error = problem;
      _busy = problem == null;
      _saving = saving;
      _downloaded = false;
    });
    return problem == null;
  }

  void _stop(String? error) => setState(() {
    _busy = false;
    _error = error;
  });

  Future<void> _download() async {
    if (!_start(saving: false)) return;
    var saved = false;
    String? error;
    try {
      saved = await widget.device.save(
        await widget.repository.letterFile(_letter),
      );
    } catch (_) {
      error = 'Не удалось сохранить файл Word';
    }
    if (!mounted) return;
    _downloaded = saved;
    _stop(error);
  }

  Future<void> _save() async {
    if (!_start(saving: true)) return;
    final result = await widget.onSave(_letter, draftId: _draftId);
    if (!mounted) return;
    if (result.document != null && result.error == null) {
      Navigator.pop(context, result.document);
      return;
    }
    _draftId = result.document?.id ?? _draftId;
    _stop(
      _draftId == null
          ? result.error
          : 'Черновик создан, но файл письма не загружен. ${result.error}',
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _close();
    },
    child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Закрыть',
          onPressed: _close,
          icon: const AppIcon(Icons.close_rounded),
        ),
        title: const Text('Письмо на бланке'),
      ),
      body: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: ResponsivePageBody(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: IgnorePointer(ignoring: _busy, child: _fields()),
                ),
              ),
              const SizedBox(height: 10),
              if (_error case final error?) AppErrorBanner(error),
              if (_downloaded)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: AppHint('Файл Word сохранён'),
                ),
              AppSheetFooterButtons(
                primaryLabel: 'В черновик',
                onPrimary: _save,
                secondaryLabel: 'Скачать Word',
                onSecondary: _busy ? null : _download,
                busy: _busy && _saving,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _field(
    String name,
    String label,
    TextEditingController controller,
    String hint, {
    bool required = false,
    int lines = 1,
    int maxLength = 500,
    Widget? suffix,
  }) => AppLabeledField(
    label: label,
    required: required,
    child: AppTextField(
      key: ValueKey('letter-$name'),
      controller: controller,
      hint: hint,
      lines: lines,
      maxLength: maxLength,
      suffix: suffix,
    ),
  );

  Widget _fields() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _field(
        'recipient',
        'Получатель',
        _recipient,
        'Например, ООО «Ромашка»',
        required: true,
      ),
      _field('address', 'Адрес', _address, 'Необязательно', lines: 2),
      _field('attention', 'Обращение', _attention, 'Имя и отчество адресата'),
      AppLabeledField(
        label: 'Дата письма',
        child: AppPickerField(
          value: corrDate(_date),
          placeholder: 'Выберите дату',
          icon: Icons.calendar_today_outlined,
          onTap: _pickDate,
        ),
      ),
      _field(
        'subject',
        'Тема',
        _subject,
        'Видна только в списке писем',
        required: true,
      ),
      _field(
        'text',
        'Текст письма',
        _text,
        'Каждая строка станет абзацем',
        required: true,
        lines: 6,
        maxLength: 20000,
      ),
      _field(
        'signatory',
        'Подписывает',
        _signatory,
        'Имя и фамилия',
        required: true,
        suffix: IconButton(
          tooltip: 'Выбрать партнёра',
          onPressed: _pickSignatory,
          icon: const AppIcon(Icons.expand_more_rounded),
        ),
      ),
      _field('position', 'Должность', _position, 'Например, Партнёр'),
      const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: AppHint(
          'Логотип, контакты и QR-код добавятся сами. Номер появится, когда '
          'партнёр подтвердит письмо',
        ),
      ),
    ],
  );
}
