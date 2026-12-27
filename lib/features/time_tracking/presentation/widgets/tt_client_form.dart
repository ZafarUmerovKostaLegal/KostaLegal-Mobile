import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/domain/admin_logic.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/tt_projects_logic.dart';
import '../tt_invoice_ui.dart';

const _macroView = 'macroview';

Future<bool> showClientForm(
  BuildContext context, {
  ClientDraft? initial,
  required Future<String?> Function(ClientDraft draft) onSave,
}) async =>
    await showAppSheet<bool>(
      context: context,
      expand: true,
      builder: (_) => _ClientForm(initial: initial, onSave: onSave),
    ) ??
    false;

class _ClientForm extends StatefulWidget {
  const _ClientForm({required this.initial, required this.onSave});

  final ClientDraft? initial;
  final Future<String?> Function(ClientDraft draft) onSave;

  @override
  State<_ClientForm> createState() => _ClientFormState();
}

class _ClientFormState extends State<_ClientForm> {
  late final _start = widget.initial ?? const ClientDraft(name: '');
  late final _name = TextEditingController(text: _start.name);
  late final _address = TextEditingController(text: _start.address);
  late final _phone = TextEditingController(text: _start.phone);
  late final _email = TextEditingController(text: _start.email);
  late final _dueDays = TextEditingController(
    text: _start.dueDays == null ? '' : '${_start.dueDays}',
  );
  late final _tax = TextEditingController(text: amountText(_start.tax));
  late final _secondTax = TextEditingController(
    text: amountText(_start.secondTax),
  );
  late final _discount = TextEditingController(
    text: amountText(_start.discount),
  );
  late final _contactName = TextEditingController(text: _start.contactName);
  late final _contactPhone = TextEditingController(text: _start.contactPhone);
  late final _contactEmail = TextEditingController(text: _start.contactEmail);
  late String _currency = _start.currency;
  late String? _integration = _start.integration;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _address,
      _phone,
      _email,
      _dueDays,
      _tax,
      _secondTax,
      _discount,
      _contactName,
      _contactPhone,
      _contactEmail,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  (ClientDraft?, String?) _read() {
    if (_name.text.trim().isEmpty) return (null, 'Введите название клиента');
    final (dueDays, dueProblem) = parseDueDays(_dueDays.text);
    final (tax, taxProblem) = parsePercent(_tax.text, 'Налог');
    final (second, secondProblem) = parsePercent(
      _secondTax.text,
      'Второй налог',
    );
    final (discount, discountProblem) = parsePercent(_discount.text, 'Скидка');
    final problem =
        dueProblem ?? taxProblem ?? secondProblem ?? discountProblem;
    if (problem != null) return (null, problem);
    return (
      ClientDraft(
        name: _name.text.trim(),
        address: _address.text.trim(),
        currency: _currency,
        dueDays: dueDays,
        tax: tax,
        secondTax: second,
        discount: discount,
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        contactName: _contactName.text.trim(),
        contactPhone: _contactPhone.text.trim(),
        contactEmail: _contactEmail.text.trim(),
        integration: _integration,
      ),
      null,
    );
  }

  Future<void> _save() async {
    final (draft, problem) = _read();
    if (draft == null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSave(draft);
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _pickCurrency() async {
    final picked = await pickCurrency(context, _currency);
    if (picked != null && mounted) setState(() => _currency = picked);
  }

  Widget _text(
    String label,
    TextEditingController controller,
    String hint, {
    TextInputType? keyboard,
    bool capitalize = true,
    int maxLength = 500,
    int lines = 1,
    bool required = false,
  }) => AppLabeledField(
    label: label,
    required: required,
    child: AppTextField(
      key: ValueKey('client-$label'),
      controller: controller,
      hint: hint,
      keyboard: keyboard,
      capitalize: capitalize,
      maxLength: maxLength,
      lines: lines,
    ),
  );

  Widget _phoneField(TextEditingController controller, String label) => _text(
    label,
    controller,
    '+998 …',
    keyboard: TextInputType.phone,
    capitalize: false,
    maxLength: 64,
  );

  Widget _emailField(TextEditingController controller, String label) => _text(
    label,
    controller,
    'name@company.com',
    keyboard: TextInputType.emailAddress,
    capitalize: false,
    maxLength: 320,
  );

  Widget _percent(TextEditingController controller, String label) => _text(
    label,
    controller,
    '0',
    keyboard: ttMoneyKeyboard,
    capitalize: false,
    maxLength: 8,
  );

  Widget _pair(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: left),
      const SizedBox(width: 8),
      Expanded(child: right),
    ],
  );

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
    header: AppSheetHeader(
      icon: Icons.business_outlined,
      title: widget.initial == null ? 'Новый клиент' : 'Изменить клиента',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _text('Название', _name, 'Название компании или имя', required: true),
        _text('Адрес', _address, 'Город, улица, дом', maxLength: 1000),
        _phoneField(_phone, 'Телефон'),
        _emailField(_email, 'Почта'),
        const AppSectionTitle('Счета'),
        _pair(
          AppLabeledField(
            label: 'Валюта',
            child: AppPickerField(
              value: _currency,
              placeholder: '',
              onTap: _pickCurrency,
            ),
          ),
          _text(
            'Оплата, дней',
            _dueDays,
            '15',
            keyboard: TextInputType.number,
            capitalize: false,
            maxLength: 4,
          ),
        ),
        _pair(
          _percent(_tax, 'Налог, %'),
          _percent(_secondTax, 'Второй налог, %'),
        ),
        _percent(_discount, 'Скидка, %'),
        const AppSectionTitle('Контактное лицо'),
        _text('Имя', _contactName, 'Имя и фамилия'),
        _phoneField(_contactPhone, 'Телефон контакта'),
        _emailField(_contactEmail, 'Почта контакта'),
        SwitchListTile.adaptive(
          value: _integration == _macroView,
          onChanged: (value) =>
              setState(() => _integration = value ? _macroView : null),
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Интеграция с MacroView',
            style: adminTitleStyle(context).copyWith(fontSize: 14),
          ),
        ),
      ],
    ),
    footer: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_error != null) AppErrorBanner(_error!),
        AppSheetFooterButtons(
          primaryLabel: widget.initial == null ? 'Добавить' : 'Сохранить',
          onPrimary: _save,
          busy: _busy,
        ),
      ],
    ),
  );
}

Future<String?> pickCurrency(BuildContext context, String current) =>
    showAppActionSheet<String>(
      context: context,
      icon: Icons.currency_exchange_rounded,
      title: 'Валюта',
      actions: [
        for (final currency in {...rateCurrencies, current})
          AppSheetActionItem(
            value: currency,
            icon: Icons.payments_outlined,
            label: currency,
            selected: currency == current,
          ),
      ],
    );

Future<bool> showContactForm(
  BuildContext context, {
  ClientContact? initial,
  required Future<String?> Function(ClientContact contact) onSave,
  Future<String?> Function()? onDelete,
}) async =>
    await showAppSheet<bool>(
      context: context,
      builder: (_) =>
          _ContactForm(initial: initial, onSave: onSave, onDelete: onDelete),
    ) ??
    false;

class _ContactForm extends StatefulWidget {
  const _ContactForm({
    required this.initial,
    required this.onSave,
    required this.onDelete,
  });

  final ClientContact? initial;
  final Future<String?> Function(ClientContact contact) onSave;
  final Future<String?> Function()? onDelete;

  @override
  State<_ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<_ContactForm> {
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _phone = TextEditingController(text: widget.initial?.phone);
  late final _email = TextEditingController(text: widget.initial?.email);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await action();
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Введите имя контакта');
      return;
    }
    _run(
      () => widget.onSave(
        ClientContact(
          id: widget.initial?.id ?? '',
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          email: _email.text.trim(),
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final confirmed = await showAppConfirmSheet(
      context: context,
      icon: Icons.delete_outline_rounded,
      title: 'Удалить контакт?',
      message: 'Контакт «${widget.initial?.name}» исчезнет у клиента.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (confirmed && mounted) await _run(widget.onDelete!);
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
    header: AppSheetHeader(
      icon: Icons.person_outline_rounded,
      title: widget.initial == null ? 'Новый контакт' : 'Контакт',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) AppErrorBanner(_error!),
        AppLabeledField(
          label: 'Имя',
          required: true,
          child: AppTextField(
            key: const ValueKey('contact-name'),
            controller: _name,
            hint: 'Имя и фамилия',
            maxLength: 500,
          ),
        ),
        AppLabeledField(
          label: 'Телефон',
          child: AppTextField(
            controller: _phone,
            hint: '+998 …',
            keyboard: TextInputType.phone,
            capitalize: false,
            maxLength: 64,
          ),
        ),
        AppLabeledField(
          label: 'Почта',
          child: AppTextField(
            controller: _email,
            hint: 'name@company.com',
            keyboard: TextInputType.emailAddress,
            capitalize: false,
            maxLength: 320,
          ),
        ),
      ],
    ),
    footer: AppSheetEditorFooter(
      canSave: true,
      busy: _busy,
      onSave: _save,
      onDelete: widget.onDelete == null ? null : _delete,
    ),
  );
}
