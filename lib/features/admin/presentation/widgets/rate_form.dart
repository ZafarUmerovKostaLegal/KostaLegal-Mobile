import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';
import '../bloc/user_card_cubit.dart';
import 'project_picker.dart';

Future<String?> pickRateDay(BuildContext context, String? current) async {
  final now = context.read<UserCardCubit>().today;
  final date = await showAppDatePicker(
    context: context,
    initialDate: DateTime.tryParse(current ?? '') ?? now,
    firstDate: DateTime(2000),
    lastDate: DateTime(now.year + 20),
  );
  return date == null ? null : toIsoDay(date);
}

class RateForm extends StatefulWidget {
  const RateForm({super.key, required this.kind, this.editing});

  final RateKind kind;
  final UserRate? editing;

  @override
  State<RateForm> createState() => _RateFormState();
}

class _RateFormState extends State<RateForm> {
  late final _amount = TextEditingController(
    text: widget.editing == null ? '' : formatNumber(widget.editing!.amount),
  )..addListener(_changed);
  late String _currency = widget.editing?.currency ?? rateCurrencies.first;
  late String? _projectId = widget.editing?.projectId;
  late String? _from = widget.editing?.from;
  late String? _to = widget.editing?.to;
  bool _closePrevious = true;
  bool _busy = false;
  String? _error;

  UserCardCubit get _cubit => context.read();

  void _changed() => setState(() => _error = null);

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  RateDraft get _draft => RateDraft(
    kind: widget.kind,
    amount: parseAmount(_amount.text) ?? 0,
    currency: _currency,
    from: _from,
    to: _to,
    projectId: _projectId,
  );

  RateClosing? get _closing => widget.editing == null
      ? rateToClose(_cubit.state.rates.rates, _draft)
      : null;

  Future<void> _pickProject() async {
    final picked = await pickProject(
      context,
      title: 'Где действует ставка',
      projects: _cubit.state.projects.catalog,
      withCommon: true,
      selectedId: _projectId,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _projectId = picked.isEmpty ? null : picked;
      _error = null;
    });
  }

  Future<void> _pickCurrency() async {
    final picked = await showAppActionSheet<String>(
      context: context,
      icon: Icons.currency_exchange_rounded,
      caption: 'Ставка',
      title: 'Валюта',
      actions: [
        for (final currency in {...rateCurrencies, _currency})
          AppSheetActionItem(
            value: currency,
            icon: Icons.payments_outlined,
            label: currency,
            selected: currency == _currency,
          ),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() {
      _currency = picked;
      _error = null;
    });
  }

  Future<void> _pickDay(String? current, ValueChanged<String> apply) async {
    final day = await pickRateDay(context, current);
    if (day == null || !mounted) return;
    setState(() {
      apply(day);
      _error = null;
    });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await _cubit.saveRate(
      _draft,
      editing: widget.editing,
      closing: _closePrevious ? _closing : null,
    );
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

  @override
  Widget build(BuildContext context) {
    final editing = widget.editing;
    final closing = _closing;
    return AppSheetLayout(
      bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      header: AppSheetHeader(
        icon: Icons.payments_outlined,
        caption: widget.kind.label,
        title: editing == null ? 'Новая ставка' : 'Изменить ставку',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) AppErrorBanner(_error!),
          AppLabeledField(
            label: 'Где действует',
            child: editing == null
                ? AppPickerField(
                    value: _projectId == null
                        ? 'Во всех проектах'
                        : _cubit.state.projects.labelOf(_projectId!),
                    placeholder: '',
                    leading: Icons.folder_outlined,
                    onTap: _pickProject,
                  )
                : Text(
                    _projectId == null
                        ? 'Во всех проектах'
                        : _cubit.state.projects.labelOf(_projectId!),
                    style: adminTitleStyle(context),
                  ),
          ),
          AppLabeledField(
            label: 'Ставка в час',
            required: true,
            child: Row(
              children: [
                Expanded(
                  child: AppTextField(
                    key: const ValueKey('rate-amount'),
                    controller: _amount,
                    hint: '0,00',
                    keyboard: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    capitalize: false,
                    maxLength: 15,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 104,
                  child: AppPickerField(
                    value: _currency,
                    placeholder: '',
                    onTap: _pickCurrency,
                  ),
                ),
              ],
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppLabeledField(
                  label: 'Действует с',
                  child: AppPickerField(
                    value: _from == null ? null : formatDay(_from!),
                    placeholder: 'Всегда',
                    icon: Icons.calendar_today_rounded,
                    onTap: () => _pickDay(_from, (day) => _from = day),
                    onClear: () => setState(() {
                      _from = null;
                      _error = null;
                    }),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppLabeledField(
                  label: 'По',
                  child: AppPickerField(
                    value: _to == null ? null : formatDay(_to!),
                    placeholder: 'Без срока',
                    icon: Icons.calendar_today_rounded,
                    onTap: () => _pickDay(_to ?? _from, (day) => _to = day),
                    onClear: () => setState(() {
                      _to = null;
                      _error = null;
                    }),
                  ),
                ),
              ),
            ],
          ),
          if (closing != null)
            SwitchListTile.adaptive(
              value: _closePrevious,
              onChanged: (value) => setState(() {
                _closePrevious = value;
                _error = null;
              }),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                'Завершить прежнюю ставку',
                style: adminTitleStyle(context).copyWith(fontSize: 14),
              ),
              subtitle: Text(
                '${formatMoney(closing.rate.amount, closing.rate.currency)} '
                'будет действовать до ${formatDay(closing.to)}',
                style: adminNoteStyle(context),
              ),
            ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: editing == null ? 'Добавить' : 'Сохранить',
        onPrimary: _save,
        busy: _busy,
      ),
    );
  }
}
