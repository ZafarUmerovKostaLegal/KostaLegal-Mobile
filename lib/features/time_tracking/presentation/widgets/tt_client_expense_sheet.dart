import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../expenses/domain/entities/expense.dart';
import '../../../expenses/domain/repositories/expenses_repository.dart';
import '../../domain/entities/timesheet_project_option.dart';
import '../../domain/tt_expense_journal.dart';
import 'tt_searchable_select.dart';
import '../tt_palette.dart';

typedef PickedExpenseFile = ({String path, String name, int size});
typedef ExpenseFilesPicker = Future<List<PickedExpenseFile>> Function();

Future<List<PickedExpenseFile>> pickExpenseFiles() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'heic', 'webp'],
  );
  final out = <PickedExpenseFile>[];
  for (final f in files) {
    final path = f.path;
    if (path == null || path.isEmpty) continue;
    out.add((path: path, name: f.name, size: await File(path).length()));
  }
  return out;
}

Future<bool?> showClientExpenseSheet(
  BuildContext context, {
  required TimesheetProjectOption project,
  required ExpensesRepository repository,
  ExpenseFilesPicker pickFiles = pickExpenseFiles,
  DateTime Function()? now,
}) {
  return showAppSheet<bool>(
    context: context,
    expand: true,
    builder: (_) => ClientExpenseSheet(
      project: project,
      repository: repository,
      pickFiles: pickFiles,
      now: now ?? DateTime.now,
    ),
  );
}

class ClientExpenseSheet extends StatefulWidget {
  const ClientExpenseSheet({
    super.key,
    required this.project,
    required this.repository,
    required this.pickFiles,
    required this.now,
  });

  final TimesheetProjectOption project;
  final ExpensesRepository repository;
  final ExpenseFilesPicker pickFiles;
  final DateTime Function() now;

  @override
  State<ClientExpenseSheet> createState() => _ClientExpenseSheetState();
}

class _ClientExpenseSheetState extends State<ClientExpenseSheet> {
  final _description = TextEditingController();
  final _amount = TextEditingController();
  final _foreign = TextEditingController();
  final _card = TextEditingController();
  final _vendor = TextEditingController();
  final _comment = TextEditingController();

  String _currency = 'UZS';
  String? _payment;
  String? _categoryId;
  List<ExpenseCategoryOption> _categories = const [];
  bool _categoriesLoading = true;
  CbuRates? _rates;
  String? _ratesError;
  final _files = <PickedExpenseFile>[];
  Map<String, String> _errors = const {};
  String? _saving;
  String? _serverError;

  late final DateTime _today = widget.now();

  String get _ymd =>
      '${_today.year}-${_today.month.toString().padLeft(2, '0')}-${_today.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _loadRates();
    _loadCategories();
    for (final c in [_amount, _foreign]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [
      _description,
      _amount,
      _foreign,
      _card,
      _vendor,
      _comment,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadRates() async {
    setState(() => _ratesError = null);
    final res = await widget.repository.cbuRates(_ymd);
    if (!mounted) return;
    res.fold((f) => setState(() => _ratesError = f.message), (r) {
      setState(() => _rates = r);
      _fillForeign();
    });
  }

  void _fillForeign() {
    final fx = _rates?.foreignPerUsd(_currency);
    if (needsForeignUsdRate(_currency) && fx != null) {
      _foreign.text = fx.toStringAsFixed(4);
    }
  }

  Future<void> _loadCategories() async {
    final res = await widget.repository.projectCategories(widget.project.id);
    if (!mounted) return;
    setState(() {
      _categoriesLoading = false;
      _categories = res.getOrElse(() => const []);
    });
  }

  double get _amountUzs {
    final rates = _rates;
    final amt = parseExpenseMoney(_amount.text) ?? 0;
    if (rates == null) return _currency == 'UZS' ? amt : 0;
    return computeAmountUzs(
      currency: _currency,
      amount: amt,
      uzsPerUsd: rates.uzsPerUsd,
      foreignPerUsd: parseExpenseMoney(_foreign.text),
    );
  }

  ClientExpenseDraft get _draft => ClientExpenseDraft(
    description: _description.text,
    amount: _amount.text,
    currency: _currency,
    paymentMethod: _payment,
    cardNumber: _card.text,
    categoryId: _categoryId,
    categoriesCount: _categories.length,
    attachments: _files.length,
    rates: _rates,
    foreignPerUsd: _foreign.text,
  );

  Future<void> _addFiles() async {
    final picked = await widget.pickFiles();
    if (!mounted || picked.isEmpty) return;
    final tooBig = picked.where((f) => f.size > expenseAttachmentMaxBytes);
    setState(() {
      _files.addAll(picked.where((f) => f.size <= expenseAttachmentMaxBytes));
      _errors = {..._errors}..remove('attachments');
    });
    if (tooBig.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Файл больше 15 МБ: ${tooBig.map((f) => f.name).join(', ')}',
          ),
        ),
      );
    }
  }

  Future<void> _save({required bool submit}) async {
    final errors = validateClientExpense(_draft, forSubmit: submit);
    setState(() {
      _errors = errors;
      _serverError = null;
    });
    if (errors.isNotEmpty) return;
    setState(() => _saving = submit ? 'submit' : 'draft');
    final repo = widget.repository;
    final created = await repo.create(
      CreateExpenseParams(
        amount: _amountUzs,
        description: _description.text.trim(),
        date: _today,
        expenseType: 'client_expense',
        isReimbursable: true,
        paymentMethod: _payment!,
        exchangeRate: _rates!.uzsPerUsd,
        reimbursementCardNumber: _payment == 'cash' ? _card.text : null,
        projectId: widget.project.id,
        expenseCategoryId: _categoryId,
        vendor: _vendor.text,
        comment: _comment.text,
      ),
    );
    String? error;
    await created.fold((f) async => error = f.message, (expense) async {
      for (final f in _files) {
        final up = await repo.uploadAttachment(
          id: expense.id,
          filePath: f.path,
          fileName: f.name,
        );
        if (up.isLeft()) {
          error =
              'Расход сохранён как черновик, но файл «${f.name}» не '
              'загрузился: ${up.fold((l) => l.message, (_) => '')}';
          return;
        }
      }
      if (submit) {
        final sent = await repo.submitAction(
          id: expense.id,
          action: ExpenseAction.submit,
        );
        sent.fold(
          (f) => error =
              'Черновик сохранён, но отправить не удалось: '
              '${f.message}',
          (_) {},
        );
      }
    });
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = null;
        _serverError = error;
      });
    }
  }

  InputDecoration _boxDecoration({String? hint, String? errorKey}) {
    final scheme = Theme.of(context).colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: scheme.ttBorder),
    );
    return InputDecoration(
      hintText: hint,
      errorText: errorKey == null ? null : _errors[errorKey],
      errorMaxLines: 2,
      filled: true,
      fillColor: scheme.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.primary, width: 1.4),
      ),
      hintStyle: TextStyle(
        color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
        fontWeight: FontWeight.w500,
        fontSize: 13,
      ),
    );
  }

  Widget _fieldLabel(String text) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          fontSize: 10.5,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _selectError(String key) {
    final message = _errors[key];
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        message,
        style: TextStyle(
          color: Theme.of(context).colorScheme.error,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = widget.project;
    final rates = _rates;
    final uzs = _amountUzs;
    final inProject = rates == null || uzs <= 0
        ? null
        : convertUzsTo(p.currency, uzs, rates);
    final busy = _saving != null;

    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.receipt_long_outlined,
        caption: 'Учёт времени',
        title: 'Новый расход',
        subtitle: journalProjectLabel(p),
        onClose: busy ? null : () => Navigator.of(context).maybePop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Проект',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            journalProjectLabel(p),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Text(
            'За клиента · возмещаемый · дата — сегодня, '
            '${_today.day.toString().padLeft(2, '0')}.'
            '${_today.month.toString().padLeft(2, '0')}.'
            '${_today.year}'
            '   ·   Валюта проекта: ${p.currency.isEmpty ? '—' : p.currency}',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 11,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          if (_categoriesLoading)
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                minHeight: 3,
                backgroundColor: scheme.primary.withValues(alpha: 0.08),
              ),
            )
          else if (_categories.isNotEmpty) ...[
            _fieldLabel('Категория расхода *'),
            TtSearchableSelect<ExpenseCategoryOption>(
              dense: true,
              value: _categoryId,
              items: _categories,
              enabled: !busy,
              valueOf: (c) => c.id,
              labelOf: (c) => c.name,
              searchTextOf: (c) => c.name,
              placeholder: 'Выберите категорию',
              emptyListText: 'Нет категорий',
              noMatchText: 'Категория не найдена',
              onSelected: (c) => setState(() {
                _categoryId = c.id;
                _errors = {..._errors}..remove('category');
              }),
            ),
            _selectError('category'),
            const SizedBox(height: 8),
          ],
          _fieldLabel('Описание *'),
          TextField(
            controller: _description,
            enabled: !busy,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            decoration: _boxDecoration(
              hint: 'Описание расхода',
              errorKey: 'description',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel('Сумма *'),
                    TextField(
                      controller: _amount,
                      enabled: !busy,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
                      ],
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                      decoration: _boxDecoration(hint: '0', errorKey: 'amount'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel('Валюта'),
                    TtSearchableSelect<String>(
                      dense: true,
                      value: _currency,
                      items: expenseCurrencies,
                      enabled: !busy,
                      valueOf: (c) => c,
                      labelOf: (c) => c,
                      searchTextOf: (c) =>
                          '$c ${expenseCurrencyLabels[c] ?? ''}',
                      placeholder: 'Валюта',
                      onSelected: (c) {
                        setState(() => _currency = c);
                        _fillForeign();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (needsForeignUsdRate(_currency)) ...[
            const SizedBox(height: 8),
            _fieldLabel('$_currency за 1 USD'),
            TextField(
              controller: _foreign,
              enabled: !busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              decoration: _boxDecoration(
                hint: 'Курс',
                errorKey: 'foreignPerUsd',
              ),
            ),
          ],
          const SizedBox(height: 6),
          _RateLine(
            rates: rates,
            error: _ratesError ?? _errors['rate'],
            amountUzs: uzs,
            currency: _currency,
            inProject: inProject,
            projectCurrency: p.currency,
            onRetry: _loadRates,
          ),
          const SizedBox(height: 10),
          _fieldLabel('Способ оплаты *'),
          TtSearchableSelect<String>(
            dense: true,
            value: _payment,
            items: expensePaymentMethods.keys.toList(),
            enabled: !busy,
            valueOf: (id) => id,
            labelOf: (id) => expensePaymentMethods[id] ?? id,
            searchTextOf: (id) => expensePaymentMethods[id] ?? id,
            placeholder: 'Выберите способ оплаты',
            emptyListText: 'Нет способов оплаты',
            onSelected: (id) => setState(() {
              _payment = id;
              _errors = {..._errors}..remove('paymentMethod');
            }),
          ),
          _selectError('paymentMethod'),
          if (_payment == 'cash') ...[
            const SizedBox(height: 8),
            _fieldLabel('Карта для возмещения *'),
            TextField(
              controller: _card,
              enabled: !busy,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
                LengthLimitingTextInputFormatter(19),
              ],
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              decoration: _boxDecoration(hint: '16 цифр', errorKey: 'card'),
            ),
          ],
          const SizedBox(height: 8),
          _fieldLabel('Поставщик'),
          TextField(
            controller: _vendor,
            enabled: !busy,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            decoration: _boxDecoration(hint: 'Поставщик'),
          ),
          const SizedBox(height: 8),
          _fieldLabel('Комментарий'),
          TextField(
            controller: _comment,
            enabled: !busy,
            minLines: 1,
            maxLines: 3,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            decoration: _boxDecoration(hint: 'Комментарий'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Документ для оплаты',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              SizedBox(
                height: 36,
                child: OutlinedButton.icon(
                  onPressed: busy || _files.length >= expenseAttachmentMaxCount
                      ? null
                      : _addFiles,
                  icon: const AppIcon(Icons.attach_file_rounded, size: 16),
                  label: const Text('Прикрепить'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.onSurfaceVariant,
                    side: BorderSide(color: scheme.outlineVariant),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
          for (final f in _files)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const AppIcon(Icons.insert_drive_file_outlined),
              title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${(f.size / 1024 / 1024).toStringAsFixed(1)} МБ'),
              trailing: IconButton(
                tooltip: 'Убрать',
                onPressed: busy ? null : () => setState(() => _files.remove(f)),
                icon: const AppIcon(Icons.close_rounded),
              ),
            ),
          Text(
            _errors['attachments'] ??
                'PDF или фото, до 15 МБ, не более '
                    '$expenseAttachmentMaxCount файлов. Для отправки на '
                    'согласование нужен хотя бы один документ.',
            style: TextStyle(
              fontSize: 11,
              height: 1.3,
              color: _errors.containsKey('attachments')
                  ? scheme.error
                  : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_serverError != null) ...[
            Text(
              _serverError!,
              style: TextStyle(color: scheme.error, fontSize: 12.5),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.onSurfaceVariant,
                      side: BorderSide(color: scheme.outlineVariant),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    onPressed: busy ? null : () => _save(submit: false),
                    child: _saving == 'draft'
                        ? const _Spinner()
                        : const Text('Черновик', maxLines: 1),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    onPressed: busy ? null : () => _save(submit: true),
                    child: _saving == 'submit'
                        ? const _Spinner()
                        : const Text('Отправить', maxLines: 1),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 20, height: 20, child: AppSpinner(strokeWidth: 2));
}

class _RateLine extends StatelessWidget {
  const _RateLine({
    required this.rates,
    required this.error,
    required this.amountUzs,
    required this.currency,
    required this.inProject,
    required this.projectCurrency,
    required this.onRetry,
  });

  final CbuRates? rates;
  final String? error;
  final double amountUzs;
  final String currency;
  final double? inProject;
  final String projectCurrency;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = TextStyle(
      color: scheme.onSurfaceVariant,
      fontSize: 11,
      height: 1.3,
    );
    if (rates == null) {
      if (error == null) {
        return Text('Загружаем курс ЦБ РУз…', style: style);
      }
      return Row(
        children: [
          Expanded(
            child: Text(
              error!,
              style: TextStyle(color: scheme.error, fontSize: 12.5),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Повторить')),
        ],
      );
    }
    final lines = <String>[
      'Курс ЦБ РУз на сегодня: 1 USD = '
          '${formatJournalMoney(rates!.uzsPerUsd, 'UZS')}',
      if (amountUzs > 0 && currency != 'UZS')
        'К возмещению: ${formatJournalMoney(amountUzs, 'UZS')}',
      if (inProject != null && projectCurrency.toUpperCase() != 'UZS')
        'В валюте проекта: ≈ '
            '${formatJournalMoney(inProject!, projectCurrency.toUpperCase())}',
    ];
    return Text(lines.join('\n'), style: style);
  }
}
