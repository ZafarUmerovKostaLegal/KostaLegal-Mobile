import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/tt_report_period.dart';
import '../../domain/weekly_reporting_lock.dart';
import '../tt_report_ui.dart';

Future<void> showTtEditUnlock(
  BuildContext context, {
  required TtUser user,
  required TimeTrackingRepository tracking,
  DateTime Function() now = DateTime.now,
}) async {
  final message = await showAppSheet<String>(
    context: context,
    builder: (_) => _UnlockSheet(user, tracking, now),
  );
  if (message != null && context.mounted) context.showAppMessage(message);
}

class _UnlockSheet extends StatefulWidget {
  const _UnlockSheet(this.user, this.tracking, this.now);

  final TtUser user;
  final TimeTrackingRepository tracking;
  final DateTime Function() now;

  @override
  State<_UnlockSheet> createState() => _UnlockSheetState();
}

class _UnlockSheetState extends State<_UnlockSheet> {
  late final _latest = WeeklyReportingLock.latestClosedDay(
    widget.now().toUtc(),
  );
  late String _day = _latest;
  bool _busy = false;
  String? _error;

  Future<void> _pick() async {
    if (_busy) return;
    final last = DateTime.parse(_latest);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: DateTime.parse(_day),
      firstDate: DateTime(last.year - 2),
      lastDate: last,
      helpText: 'Закрытый день',
    );
    if (picked != null && mounted) setState(() => _day = ttIsoDate(picked));
  }

  Future<void> _grant() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.tracking.grantEditUnlock(
      authUserId: widget.user.id,
      workDate: _day,
    );
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
      (until) {
        final day = ttFormatShortIso(_day, withYear: true);
        Navigator.of(context).pop(
          until == null
              ? 'День $day открыт для правок на 24 часа'
              : 'День $day открыт для правок до '
                    '${ttMomentLabel(until.toIso8601String())}',
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.lock_open_rounded,
      caption: widget.user.label,
      title: 'Открыть закрытый день',
      onClose: () => Navigator.of(context).pop(),
    ),
    bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?) AppErrorBanner(error),
        AppLabeledField(
          label: 'День',
          required: true,
          child: AppPickerField(
            value: ttFormatShortIso(_day, withYear: true),
            placeholder: '',
            icon: Icons.calendar_today_rounded,
            onTap: _pick,
          ),
        ),
        const SizedBox(height: 4),
        const AppHint(
          'Сотрудник сможет добавлять, менять и удалять записи за этот день '
          '24 часа. Повторное открытие продлит срок. Предупредите сотрудника: '
          'уведомление ему не придёт. В приложении ему нужно открыть этот день '
          'и нажать на замок.',
        ),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Открыть на 24 часа',
      primaryFlex: 2,
      onPrimary: _busy ? null : _grant,
      busy: _busy,
    ),
  );
}
