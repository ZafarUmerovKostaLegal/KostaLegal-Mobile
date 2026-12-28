import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_form.dart';
import '../../domain/expense_money.dart';
import '../bloc/expense_form_cubit.dart';
import '../expense_ui.dart';
import 'expense_person_picker.dart';
import 'expense_files.dart';

typedef ExpenseFormResult = ({Expense? saved, bool done});

Future<ExpenseFormResult> showExpenseForm(
  BuildContext context, {
  required ExpenseFormCubit cubit,
  required bool canUseCompanyType,
  bool canSubmit = true,
  FileDevice device = const PlatformFileDevice(),
}) async {
  try {
    await showAppSheet<void>(
      context: context,
      expand: true,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: ExpenseFormSheet(
          canUseCompanyType: canUseCompanyType,
          canSubmit: canSubmit,
          device: device,
        ),
      ),
    );
    return (saved: cubit.state.saved, done: cubit.state.done);
  } finally {
    await cubit.close();
  }
}

class ExpenseFormSheet extends StatefulWidget {
  const ExpenseFormSheet({
    super.key,
    required this.canUseCompanyType,
    required this.canSubmit,
    required this.device,
  });

  final bool canUseCompanyType;
  final bool canSubmit;
  final FileDevice device;

  @override
  State<ExpenseFormSheet> createState() => _ExpenseFormSheetState();
}

class _ExpenseFormSheetState extends State<ExpenseFormSheet> {
  late final ExpenseFormCubit _cubit = context.read<ExpenseFormCubit>();
  late final _description = _controller(_cubit.state.values.description);
  late final _amount = _controller(_cubit.state.values.amount);
  late final _card = _controller(_cubit.state.values.card);
  late final _vendor = _controller(_cubit.state.values.vendor);
  late final _comment = _controller(_cubit.state.values.comment);
  final _controllers = <TextEditingController>[];
  final _anchors = {for (final f in ExpenseField.values) f: GlobalKey()};

  TextEditingController _controller(String text) {
    final controller = TextEditingController(text: text);
    _controllers.add(controller);
    return controller;
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _sync(ExpenseFormValues values) {
    for (final (controller, text) in [
      (_description, values.description),
      (_amount, values.amount),
      (_card, values.card),
      (_vendor, values.vendor),
      (_comment, values.comment),
    ]) {
      if (controller.text != text) controller.text = text;
    }
  }

  Future<void> _save({required bool submit}) async {
    FocusScope.of(context).unfocus();
    await _cubit.save(submit: submit);
    if (!mounted) return;
    if (_cubit.state.done) {
      Navigator.of(context).pop();
      return;
    }
    final first = ExpenseField.values
        .where(_cubit.state.errors.containsKey)
        .firstOrNull;
    final target = _anchors[first]?.currentContext;
    if (target != null) {
      await Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 250),
        alignment: 0.2,
      );
    }
  }

  Future<void> _choose(
    String title,
    IconData icon,
    Map<String, String> options,
    String? current,
    ValueChanged<String> onChosen,
  ) async {
    FocusScope.of(context).unfocus();
    final chosen = await showAppActionSheet<String>(
      context: context,
      title: title,
      caption: 'Расход',
      icon: icon,
      actions: [
        for (final MapEntry(:key, :value) in options.entries)
          AppSheetActionItem(
            value: key,
            icon: icon,
            label: value,
            selected: key == (current ?? ''),
          ),
      ],
    );
    if (chosen != null && mounted) onChosen(chosen);
  }

  Future<void> _pickPartner(List<ExpensePerson> partners) async {
    FocusScope.of(context).unfocus();
    final chosen = await showExpensePersonPicker(
      context,
      'Чей расход',
      partners,
    );
    if (chosen != null && mounted) _cubit.setPartner(chosen.id);
  }

  Future<void> _pickProject(List<ExpenseProjectOption> projects) async {
    FocusScope.of(context).unfocus();
    final chosen = await showAppSearchSheet<ExpenseProjectOption>(
      context: context,
      title: 'Проект',
      icon: Icons.work_outline_rounded,
      searchHint: 'Проект, код или клиент',
      emptyText: 'Проектов не нашли',
      search: (query) => searchExpenseProjects(projects, query),
      itemBuilder: (context, project, onTap) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        title: Text(project.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: AppHint([project.client, ?project.code].join(' · ')),
        onTap: onTap,
      ),
    );
    if (chosen != null && mounted) _cubit.setProject(chosen);
  }

  Future<void> _pickDate(DateTime current) async {
    FocusScope.of(context).unfocus();
    final first = DateTime(2020);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current.isAfter(_cubit.today) ? _cubit.today : current,
      firstDate: current.isBefore(first) ? current : first,
      lastDate: _cubit.today,
    );
    if (picked != null && mounted) _cubit.setDate(picked);
  }

  Future<void> _addFiles(ExpenseFileKind kind) async {
    final files = await pickExpenseAttachments(
      context,
      widget.device,
      title: kind.label,
    );
    if (mounted) _cubit.addFiles(kind, files);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<ExpenseFormCubit, ExpenseFormState>(
    listenWhen: (before, after) => before.values != after.values,
    listener: (_, state) => _sync(state.values),
    builder: (context, state) {
      final partner = state.values.isPartner;
      final draftOnly = !widget.canSubmit && !partner;
      return PopScope(
        canPop: !state.busy,
        child: AppSheetLayout(
          header: AppSheetHeader(
            icon: Icons.receipt_long_outlined,
            caption: 'Заявка на расход',
            title: _cubit.creating ? 'Новый расход' : 'Изменить расход',
            onClose: state.busy ? null : () => Navigator.of(context).maybePop(),
          ),
          bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          body: AbsorbPointer(
            absorbing: state.busy,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._main(state),
                ..._money(state),
                if (state.values.isClient) ..._client(state),
                ..._files(state),
              ],
            ),
          ),
          footer: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.error ??
                      (state.errors.isEmpty
                          ? null
                          : 'Проверьте поля: '
                                '${state.errors.values.first}')
                  case final message?) ...[
                AppHint(message, error: true),
                const SizedBox(height: 8),
              ],
              AppSheetFooterButtons(
                primaryLabel: partner
                    ? 'Записать расход'
                    : draftOnly
                    ? 'Сохранить'
                    : 'Отправить',
                onPrimary: () => _save(submit: !draftOnly),
                secondaryLabel: partner || draftOnly ? 'Отмена' : 'Черновик',
                onSecondary: partner || draftOnly
                    ? null
                    : () => _save(submit: false),
                busy: state.busy,
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _field(
    ExpenseFormState state,
    ExpenseField? field, {
    required String label,
    required Widget child,
    bool required = false,
    List<String?> hints = const [],
  }) => AppLabeledField(
    key: _anchors[field],
    label: label,
    required: required,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        if (state.errors[field] case final error?) ...[
          const SizedBox(height: 5),
          AppHint(error, error: true),
        ],
        for (final hint in hints)
          if (hint != null) ...[const SizedBox(height: 5), AppHint(hint)],
      ],
    ),
  );

  Widget _lookup<T>(
    ExpenseLookup<T> lookup, {
    required String? value,
    required String placeholder,
    required String empty,
    required VoidCallback onRetry,
    required ValueChanged<List<T>> onPick,
    VoidCallback? onClear,
  }) {
    if (lookup.error case final error?) {
      return AppErrorBanner(error, onRetry: onRetry);
    }
    if (!lookup.loading && lookup.items.isEmpty) return AppHint(empty);
    return AppPickerField(
      value: value,
      placeholder: lookup.loading ? 'Загружаем…' : placeholder,
      onTap: () {
        if (!lookup.loading) onPick(lookup.items);
      },
      onClear: onClear,
    );
  }

  List<Widget> _main(ExpenseFormState state) {
    final v = state.values;
    final types = expenseFormTypes(
      scope: _cubit.scope,
      canUseCompanyType: widget.canUseCompanyType,
      current: _cubit.initialType,
    );
    final partner = state.partners.items
        .where((p) => p.id == v.partnerId)
        .firstOrNull;
    return [
      if (types.length > 1)
        _field(
          state,
          ExpenseField.type,
          label: 'Тип расхода',
          required: true,
          child: AppPickerField(
            value: ExpenseCatalog.typeLabel(v.type),
            placeholder: 'Выберите тип',
            onTap: () => _choose(
              'Тип расхода',
              Icons.category_outlined,
              types,
              v.type,
              _cubit.setType,
            ),
          ),
        ),
      if (v.isPartner) ...[
        _field(
          state,
          ExpenseField.subtype,
          label: 'Категория расхода партнёра',
          required: true,
          child: AppPickerField(
            value: ExpenseCatalog.categoryLabel(v.subtype),
            placeholder: 'Выберите категорию',
            onTap: () => _choose(
              'Категория расхода',
              Icons.label_outline_rounded,
              ExpenseCatalog.partnerCategories,
              v.subtype,
              _cubit.setSubtype,
            ),
          ),
        ),
        _field(
          state,
          null,
          label: 'Партнёр (чей расход)',
          hints: const [
            'Необязательно. Расход партнёра сразу записывается '
                'в статусе «Одобрено».',
          ],
          child: _lookup(
            state.partners,
            value: v.partnerId == null
                ? null
                : partner?.name ?? 'Пользователь #${v.partnerId}',
            placeholder: 'Не указан',
            empty: 'Список партнёров пуст',
            onRetry: _cubit.loadPartners,
            onPick: _pickPartner,
            onClear: () => _cubit.setPartner(null),
          ),
        ),
      ],
      _field(
        state,
        ExpenseField.description,
        label: 'Описание расхода',
        required: true,
        child: AppTextField(
          controller: _description,
          hint: 'Например: такси, канцтовары, гостиница',
          lines: 2,
          onChanged: _cubit.setDescription,
        ),
      ),
      if (v.type == 'other')
        _field(
          state,
          ExpenseField.comment,
          label: 'Комментарий',
          required: v.reimbursable,
          child: AppTextField(
            controller: _comment,
            hint: 'Поясните суть расхода',
            lines: 2,
            onChanged: _cubit.setComment,
          ),
        ),
    ];
  }

  List<Widget> _money(ExpenseFormState state) {
    final v = state.values;
    final uzs = v.amountUzs;
    final usd = v.equivalentUsd;
    final rate = v.uzsPerUsd;
    final foreign = v.foreignPerUsd;
    return [
      _field(
        state,
        ExpenseField.date,
        label: 'Дата расхода',
        required: true,
        hints: [
          if (v.isClient && _cubit.creating)
            'Для расхода за клиента дата всегда сегодняшняя',
        ],
        child: v.isClient
            ? Text(
                formatExpenseDate(v.date),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              )
            : AppPickerField(
                value: formatExpenseDate(v.date),
                placeholder: 'Выберите дату',
                icon: Icons.calendar_today_rounded,
                onTap: () => _pickDate(v.date),
              ),
      ),
      _field(
        state,
        ExpenseField.amount,
        label: 'Сумма',
        required: true,
        hints: [
          if (v.currency != 'UZS' && uzs > 0)
            'К сохранению: ${formatMoney(uzs, currency: 'UZS')}',
          if (v.currency != 'USD' && usd != null)
            'Эквивалент: ${formatMoney(usd, currency: 'USD')}',
          if (!v.isPartner)
            approvalRoutingHint(state.routing, uzs, formatMoney),
        ],
        child: Row(
          children: [
            Expanded(
              child: AppTextField(
                controller: _amount,
                hint: '0',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                capitalize: false,
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s\u00a0]')),
                ],
                onChanged: _cubit.setAmount,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 104,
              child: AppPickerField(
                value: v.currency,
                placeholder: 'Валюта',
                onTap: () => _choose(
                  'Валюта суммы',
                  Icons.currency_exchange_rounded,
                  {
                    for (final c in expenseCurrencies)
                      c: '$c — ${expenseCurrencyLabels[c]}',
                  },
                  v.currency,
                  _cubit.setCurrency,
                ),
              ),
            ),
          ],
        ),
      ),
      _field(
        state,
        ExpenseField.rate,
        label: 'Курс',
        child: state.ratesError != null && (rate == null || v.cbu == null)
            ? AppErrorBanner(state.ratesError!, onRetry: _cubit.retryRates)
            : AppHint(
                rate == null
                    ? 'Загружаем курс ЦБ РУз…'
                    : [
                        '1 USD = ${formatMoney(rate, currency: 'UZS')}',
                        if (foreign != null)
                          '1 USD = '
                              '${formatMoney(roundMoney(foreign), currency: v.currency)}',
                        v.usesOwnRate
                            ? 'Курс, сохранённый в заявке'
                            : 'Курс ЦБ РУз на ${formatExpenseDate(v.date)}',
                      ].join('\n'),
              ),
      ),
      _field(
        state,
        ExpenseField.payment,
        label: 'Способ оплаты',
        required: true,
        child: AppPickerField(
          value: ExpenseCatalog.paymentLabel(v.payment),
          placeholder: 'Выберите способ оплаты',
          leading: v.payment == null ? null : expensePaymentIcon(v.payment),
          onTap: () => _choose(
            'Способ оплаты',
            Icons.payments_outlined,
            ExpenseCatalog.payments,
            v.payment,
            _cubit.setPayment,
          ),
        ),
      ),
      if (v.usesCard)
        _field(
          state,
          ExpenseField.card,
          label: 'Номер карты для возмещения',
          required: true,
          hints: const [
            'Карта сотрудника, на которую фирма вернёт личные средства',
          ],
          child: AppTextField(
            controller: _card,
            hint: '0000 0000 0000 0000',
            keyboard: TextInputType.number,
            capitalize: false,
            formatters: const [ExpenseCardFormatter()],
            onChanged: _cubit.setCard,
          ),
        ),
      if (!v.isPartner)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: MergeSemantics(
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Возмещаемый клиентом',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 2),
                      AppHint('Этот расход потом компенсирует клиент'),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Switch.adaptive(
                  value: v.reimbursable,
                  onChanged: _cubit.setReimbursable,
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _client(ExpenseFormState state) {
    final v = state.values;
    final project = state.projects.items
        .where((p) => p.id == v.projectId)
        .firstOrNull;
    final category = state.categories.items
        .where((c) => c.id == v.categoryId)
        .firstOrNull;
    return [
      const AppSectionTitle('Клиент и проект'),
      _field(
        state,
        ExpenseField.project,
        label: 'Проект',
        required: v.reimbursable,
        hints: [if (project != null) 'Клиент: ${project.client}'],
        child: _lookup(
          state.projects,
          value: v.projectId == null
              ? null
              : project?.name ??
                    (state.projects.loading
                        ? null
                        : 'Проект не найден в справочнике'),
          placeholder: 'Выберите проект',
          empty: 'Проектов пока нет: их добавляют в учёте времени',
          onRetry: _cubit.loadProjects,
          onPick: _pickProject,
          onClear: () => _cubit.setProject(null),
        ),
      ),
      if (v.projectId != null)
        _field(
          state,
          ExpenseField.category,
          label: 'Категория расхода',
          required: v.reimbursable && state.categories.items.isNotEmpty,
          child: _lookup(
            state.categories,
            value: category?.name,
            placeholder: 'Выберите категорию',
            empty: 'Для этого проекта категории не настроены',
            onRetry: _cubit.retryCategories,
            onPick: (items) => _choose(
              'Категория расхода',
              Icons.label_outline_rounded,
              {for (final c in items) c.id: c.name},
              v.categoryId,
              _cubit.setCategory,
            ),
            onClear: () => _cubit.setCategory(null),
          ),
        ),
      _field(
        state,
        null,
        label: 'Контрагент / поставщик',
        child: AppTextField(
          controller: _vendor,
          hint: 'Подставляется из клиента проекта',
          onChanged: _cubit.setVendor,
        ),
      ),
      _field(
        state,
        ExpenseField.comment,
        label: 'Комментарий',
        child: AppTextField(
          controller: _comment,
          hint: 'Дополнительная информация',
          lines: 2,
          onChanged: _cubit.setComment,
        ),
      ),
    ];
  }

  List<Widget> _files(ExpenseFormState state) {
    final legacy = state.existing.where(
      (a) => a.kind == ExpenseFileKind.legacy,
    );
    return [
      const AppSectionTitle('Документы'),
      for (final (kind, picked, hint) in [
        (
          ExpenseFileKind.document,
          state.documents,
          'Счёт, накладная или договор',
        ),
        (
          ExpenseFileKind.receipt,
          state.receipts,
          'Чек или выписка. Можно добавить позже',
        ),
      ])
        _field(
          state,
          kind == ExpenseFileKind.document ? ExpenseField.documents : null,
          label: kind.label,
          required:
              kind == ExpenseFileKind.document &&
              state.values.reimbursable &&
              !state.values.isPartner,
          hints: [hint],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in state.existing.where((a) => a.kind == kind))
                ExpenseFileRow(name: a.name, size: a.size, note: 'Загружен'),
              for (final file in picked)
                ExpenseFileRow(
                  name: file.name,
                  size: file.size,
                  onRemove: () => _cubit.removeFile(kind, file),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: state.files.total >= expenseAttachmentMaxCount
                      ? null
                      : () => _addFiles(kind),
                  style: appButtonStyle,
                  icon: const AppIcon(Icons.attach_file_rounded, size: 18),
                  label: const Text('Прикрепить'),
                ),
              ),
            ],
          ),
        ),
      for (final a in legacy)
        ExpenseFileRow(name: a.name, size: a.size, note: 'Загружен ранее'),
      const AppHint(
        'Любой формат, до 15 МБ, не больше '
        '$expenseAttachmentMaxCount файлов на заявку',
      ),
      if (state.busy) ...[
        const SizedBox(height: 12),
        const Center(child: AppSpinner()),
      ],
    ];
  }
}

class ExpenseCardFormatter extends TextInputFormatter {
  const ExpenseCardFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = formatExpenseCard(newValue.text);
    final cursor = newValue.selection.end;
    final before = cursor < 0
        ? text.length
        : formatExpenseCard(newValue.text.substring(0, cursor)).length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: before > text.length ? text.length : before,
      ),
    );
  }
}
