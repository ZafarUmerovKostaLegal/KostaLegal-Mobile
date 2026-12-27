import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/workday_settings.dart';

Future<WorkdaySettings?> showWorkdaySettingsSheet({
  required BuildContext context,
  required WorkdaySettings initial,
}) {
  return showAppSheet<WorkdaySettings>(
    context: context,
    builder: (context) => _WorkdaySettingsSheet(initial: initial),
  );
}

class _WorkdaySettingsSheet extends StatefulWidget {
  const _WorkdaySettingsSheet({required this.initial});

  final WorkdaySettings initial;

  @override
  State<_WorkdaySettingsSheet> createState() => _WorkdaySettingsSheetState();
}

class _WorkdaySettingsSheetState extends State<_WorkdaySettingsSheet> {
  late final TextEditingController _start;
  late final TextEditingController _end;
  late final TextEditingController _lateMinutes;
  late final TextEditingController _dailyHours;

  @override
  void initState() {
    super.initState();
    _start = TextEditingController(text: widget.initial.startTime);
    _end = TextEditingController(text: widget.initial.endTime);
    _lateMinutes = TextEditingController(text: '${widget.initial.lateMinutes}');
    _dailyHours = TextEditingController(
      text: widget.initial.dailyHours.toString(),
    );
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    _lateMinutes.dispose();
    _dailyHours.dispose();
    super.dispose();
  }

  void _save() {
    final lateMinutes = int.tryParse(_lateMinutes.text.trim());
    final dailyHours = double.tryParse(_dailyHours.text.trim());
    if (lateMinutes == null || dailyHours == null) return;

    Navigator.of(context).pop(
      WorkdaySettings(
        startTime: _start.text.trim(),
        endTime: _end.text.trim(),
        lateMinutes: lateMinutes,
        dailyHours: dailyHours,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.schedule_rounded,
        caption: 'Посещаемость',
        title: 'Настройки рабочего дня',
        subtitle: 'Граница опоздания и норма часов для всех сотрудников',
        onClose: () => Navigator.of(context).maybePop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _timeField('Начало дня', _start)),
              const SizedBox(width: 12),
              Expanded(child: _timeField('Конец дня', _end)),
            ],
          ),
          const SizedBox(height: 12),
          _field(
            'Предел опоздания (минут)',
            _lateMinutes,
            helper: 'Приход позже начала дня + эти минуты = опоздание',
            keyboard: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          const SizedBox(height: 12),
          _field(
            'Норма часов в день',
            _dailyHours,
            helper: 'Больше этого времени = переработка',
            keyboard: const TextInputType.numberWithOptions(decimal: true),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Сохранить',
        onPrimary: _save,
      ),
    );
  }

  Widget _timeField(String label, TextEditingController controller) {
    return TextField(
      controller: controller,
      readOnly: true,
      onTap: () async {
        final parts = controller.text.split(':');
        final picked = await showAppTimePicker(
          context: context,
          initialTime: TimeOfDay(
            hour: int.tryParse(parts.first) ?? 9,
            minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
        );
        if (picked == null) return;
        controller.text =
            '${picked.hour.toString().padLeft(2, '0')}:'
            '${picked.minute.toString().padLeft(2, '0')}';
      },
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: const AppIcon(Icons.schedule_rounded),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    String? helper,
    TextInputType? keyboard,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
