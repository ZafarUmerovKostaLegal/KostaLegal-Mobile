import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/platform/app_platform.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../domain/calendar_reminders.dart';
import '../bloc/calendar_reminder_cubit.dart';

class CalendarReminderOverlay extends StatefulWidget {
  const CalendarReminderOverlay({
    super.key,
    required this.cubit,
    required this.navigator,
    this.onAddTime,
  });

  final CalendarReminderCubit cubit;
  final GlobalKey<NavigatorState> navigator;
  final void Function(CalendarReminder reminder)? onAddTime;

  @override
  State<CalendarReminderOverlay> createState() =>
      _CalendarReminderOverlayState();
}

class _CalendarReminderOverlayState extends State<CalendarReminderOverlay>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.cubit.resume();
    if (state == AppLifecycleState.paused) widget.cubit.pause();
  }

  Future<void> _snooze(CalendarReminder reminder) async {
    final context = widget.navigator.currentContext;
    if (context == null) return;
    final minutes = await showAppActionSheet<int>(
      context: context,
      icon: Icons.snooze_rounded,
      caption: 'Отложить напоминание',
      title: reminder.subject,
      actions: [
        for (final value in reminderSnoozeMinutes)
          AppSheetActionItem(
            value: value,
            icon: Icons.schedule_rounded,
            label: 'Через ${snoozeLabel(value)}',
          ),
      ],
    );
    if (minutes != null) widget.cubit.snooze(reminder.id, minutes);
  }

  void _addTime(CalendarReminder reminder) {
    widget.cubit.dismiss(reminder.id);
    widget.onAddTime!(reminder);
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<CalendarReminderCubit, List<CalendarReminder>>(
        bloc: widget.cubit,
        listenWhen: (previous, next) {
          final known = {for (final r in previous) r.id};
          return next.any((r) => !known.contains(r.id));
        },
        listener: (_, _) => unawaited(HapticFeedback.mediumImpact()),
        builder: (context, reminders) => Align(
          alignment: Alignment.topCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, -0.25),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: reminders.isEmpty
                      ? const SizedBox.shrink()
                      : _ReminderCard(
                          reminders: reminders,
                          onDismiss: (r) => widget.cubit.dismiss(r.id),
                          onDismissAll: widget.cubit.dismissAll,
                          onSnooze: _snooze,
                          onAddTime: widget.onAddTime == null ? null : _addTime,
                        ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.reminders,
    required this.onDismiss,
    required this.onDismissAll,
    required this.onSnooze,
    this.onAddTime,
  });

  final List<CalendarReminder> reminders;
  final void Function(CalendarReminder) onDismiss;
  final VoidCallback onDismissAll;
  final void Function(CalendarReminder) onSnooze;
  final void Function(CalendarReminder)? onAddTime;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final content = Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Напоминания',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onDismissAll,
                  child: Text(
                    reminders.length == 1 ? 'Прекратить' : 'Прекратить все',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.45,
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 10),
              itemCount: reminders.length,
              separatorBuilder: (_, _) => Divider(
                height: 13,
                indent: 16,
                endIndent: 16,
                color: scheme.outlineVariant.withValues(alpha: 0.6),
              ),
              itemBuilder: (context, index) =>
                  _item(context, reminders[index], scheme),
            ),
          ),
        ],
      ),
    );
    if (AppPlatform.isCupertino) {
      return LiquidGlass(
        radius: 24,
        style: LiquidGlassStyle.thick,
        child: content,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: content,
    );
  }

  Widget _item(
    BuildContext context,
    CalendarReminder reminder,
    ColorScheme scheme,
  ) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            AppIcon(
              Icons.calendar_today_outlined,
              size: 20,
              color: scheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reminder.subject,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    reminder.allDay
                        ? '${reminder.untilLabel} · ${reminder.timeLabel}'
                        : reminder.timeLabel,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (!reminder.allDay) ...[
              const SizedBox(width: 8),
              Text(
                reminder.untilLabel,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: scheme.primary,
                ),
              ),
            ],
          ],
        ),
        Row(
          children: [
            if (onAddTime != null)
              TextButton(
                onPressed: () => onAddTime!(reminder),
                child: const Text('Добавить время'),
              ),
            const Spacer(),
            TextButton(
              onPressed: () => onSnooze(reminder),
              child: const Text('Отложить'),
            ),
            if (reminders.length > 1)
              Semantics(
                label: 'Прекратить: ${reminder.subject}',
                button: true,
                excludeSemantics: true,
                child: IconButton(
                  onPressed: () => onDismiss(reminder),
                  icon: const AppIcon(Icons.close_rounded, size: 20),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
