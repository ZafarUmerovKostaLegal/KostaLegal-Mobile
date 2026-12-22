import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../bloc/user_card_cubit.dart';
import 'rate_form.dart';

class RateChangeForm extends StatefulWidget {
  const RateChangeForm({super.key, required this.rate, required this.scope});

  final UserRate rate;
  final String scope;

  @override
  State<RateChangeForm> createState() => _RateChangeFormState();
}

class _RateChangeFormState extends State<RateChangeForm> {
  late final _amount = TextEditingController()
    ..addListener(() => setState(() => _error = null));
  String? _from;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final day = await pickRateDay(context, _from);
    if (day == null || !mounted) return;
    setState(() {
      _from = day;
      _error = null;
    });
  }

  Future<void> _save() async {
    final from = _from;
    if (from == null) {
      setState(() => _error = 'Укажите, с какого дня действует новая ставка');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.read<UserCardCubit>().changeRateFrom(
      widget.rate,
      from: from,
      amount: parseAmount(_amount.text) ?? 0,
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

  String? get _preview {
    final from = _from;
    final amount = parseAmount(_amount.text) ?? 0;
    final before = from == null ? null : dayBefore(from);
    if (from == null || before == null || amount <= 0) return null;
    final rate = widget.rate;
    return 'До ${formatDay(before)} — '
        '${formatMoney(rate.amount, rate.currency)}, '
        'с ${formatDay(from)} — ${formatMoney(amount, rate.currency)}.';
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
    header: AppSheetHeader(
      icon: Icons.event_repeat_rounded,
      title: 'Сменить ставку с даты',
      subtitle: widget.scope,
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) AppErrorBanner(_error!),
        AppLabeledField(
          label: 'Действует с',
          required: true,
          child: AppPickerField(
            value: _from == null ? null : formatDay(_from!),
            placeholder: 'Выберите дату',
            icon: Icons.calendar_today_rounded,
            onTap: _pickDay,
          ),
        ),
        AppLabeledField(
          label: 'Новая ставка в час, ${widget.rate.currency}',
          required: true,
          child: AppTextField(
            key: const ValueKey('rate-change-amount'),
            controller: _amount,
            hint: '0,00',
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            capitalize: false,
            maxLength: 15,
          ),
        ),
        if (_preview != null) AppHint(_preview!),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Сменить',
      onPrimary: _save,
      busy: _busy,
    ),
  );
}
