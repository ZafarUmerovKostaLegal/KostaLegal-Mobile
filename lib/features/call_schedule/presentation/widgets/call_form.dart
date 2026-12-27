import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/call_logic.dart';
import '../../domain/call_models.dart';
import '../bloc/call_schedule_cubit.dart';
import 'call_event_sheet.dart';

class CallForm extends StatefulWidget {
  const CallForm({super.key, required this.day});

  final DateTime day;

  @override
  State<CallForm> createState() => _CallFormState();
}

class _CallFormState extends State<CallForm> {
  final _subject = TextEditingController();
  final _note = TextEditingController();
  late DateTime _day = widget.day;
  TimeOfDay _from = const TimeOfDay(hour: 10, minute: 0);
  TimeOfDay _to = const TimeOfDay(hour: 10, minute: 30);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _note.dispose();
    super.dispose();
  }

  DateTime _at(TimeOfDay time) =>
      DateTime(_day.year, _day.month, _day.day, time.hour, time.minute);

  String _clock(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDay() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(widget.day.year - 1),
      lastDate: DateTime(widget.day.year + 3),
    );
    if (picked != null && mounted) setState(() => _day = picked);
  }

  Future<void> _pickFrom() async {
    final picked = await showAppTimePicker(
      context: context,
      initialTime: _from,
    );
    if (picked == null || !mounted) return;
    setState(() {
      final length = _at(_to).difference(_at(_from));
      _from = picked;
      final end = _at(picked).add(length);
      if (length > Duration.zero && callDay(end) == callDay(_at(picked))) {
        _to = TimeOfDay.fromDateTime(end);
      }
    });
  }

  Future<void> _pickTo() async {
    final picked = await showAppTimePicker(context: context, initialTime: _to);
    if (picked != null && mounted) setState(() => _to = picked);
  }

  Future<void> _save() async {
    final draft = CallDraft(
      subject: _subject.text,
      start: _at(_from),
      end: _at(_to),
      note: _note.text,
    );
    final problem = callDraftProblem(draft);
    setState(() {
      _error = problem;
      _busy = problem == null;
    });
    if (problem != null) return;
    final error = await context.read<CallScheduleCubit>().create(draft);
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
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
    header: const AppSheetHeader(
      icon: Icons.phone_in_talk_outlined,
      title: 'Новый звонок',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) AppErrorBanner(_error!),
        AppLabeledField(
          label: 'Тема',
          required: true,
          child: AppTextField(
            key: const ValueKey('call-subject'),
            controller: _subject,
            hint: 'Созвон с клиентом',
            maxLength: 500,
          ),
        ),
        AppLabeledField(
          label: 'Дата',
          child: AppPickerField(
            value: callDateLong(_day),
            placeholder: 'Выберите дату',
            icon: Icons.calendar_month_outlined,
            onTap: _pickDay,
          ),
        ),
        Row(
          children: [
            Expanded(
              child: AppLabeledField(
                label: 'Начало',
                child: AppPickerField(
                  value: _clock(_from),
                  placeholder: 'Время',
                  icon: Icons.schedule_rounded,
                  onTap: _pickFrom,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppLabeledField(
                label: 'Окончание',
                child: AppPickerField(
                  value: _clock(_to),
                  placeholder: 'Время',
                  icon: Icons.schedule_rounded,
                  onTap: _pickTo,
                ),
              ),
            ),
          ],
        ),
        AppLabeledField(
          label: 'Описание',
          child: AppTextField(
            key: const ValueKey('call-note'),
            controller: _note,
            hint: 'Повестка, участники, ссылка на встречу',
            lines: 3,
          ),
        ),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Создать',
      onPrimary: _save,
      busy: _busy,
    ),
  );
}
