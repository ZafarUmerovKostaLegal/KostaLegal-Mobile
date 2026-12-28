import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_access_logic.dart';
import '../../domain/file_admin_models.dart';
import 'admin_parts.dart';

typedef RuleOption<T> = ({
  T value,
  String label,
  String hint,
  IconData icon,
  Color color,
  bool enabled,
});

typedef RuleChoice<T> = ({T? level, RuleTerms terms});

Future<RuleChoice<T>?> showRuleSheet<T extends Object>(
  BuildContext context, {
  required String title,
  required String subtitle,
  required List<RuleOption<T>> options,
  T? selected,
  RuleTerms terms = const RuleTerms(),
  String? resetLabel,
  String notice = '',
}) => showAppSheet<RuleChoice<T>>(
  context: context,
  builder: (_) => _RuleSheet<T>(
    title: title,
    subtitle: subtitle,
    options: options,
    selected: selected,
    terms: terms,
    resetLabel: resetLabel,
    notice: notice,
  ),
);

class _RuleSheet<T extends Object> extends StatefulWidget {
  const _RuleSheet({
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selected,
    required this.terms,
    required this.resetLabel,
    required this.notice,
  });

  final String title;
  final String subtitle;
  final List<RuleOption<T>> options;
  final T? selected;
  final RuleTerms terms;
  final String? resetLabel;
  final String notice;

  @override
  State<_RuleSheet<T>> createState() => _RuleSheetState<T>();
}

class _RuleSheetState<T extends Object> extends State<_RuleSheet<T>> {
  late final _note = TextEditingController(text: widget.terms.note);
  late T? _level = widget.selected;
  late DateTime? _until = widget.terms.until;
  late DateTime? _paused = widget.terms.suspended(DateTime.now())
      ? widget.terms.suspendedUntil
      : null;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<DateTime?> _day(DateTime? current) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current == null || current.isBefore(today) ? today : current,
      firstDate: today,
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    return picked == null ? null : endOfDay(picked);
  }

  Future<void> _pickUntil() async {
    final day = await _day(_until);
    if (day != null && mounted) setState(() => _until = day);
  }

  Future<void> _pickPaused() async {
    final day = await _day(_paused);
    if (day != null && mounted) setState(() => _paused = day);
  }

  void _pause(int days) {
    final now = DateTime.now();
    setState(
      () => _paused = endOfDay(DateTime(now.year, now.month, now.day + days)),
    );
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.lock_person_outlined,
      title: widget.title,
      subtitle: widget.subtitle,
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.notice.isNotEmpty) NoticeCard(text: widget.notice),
        for (final option in widget.options)
          _Option(
            option: option,
            selected: option.value == _level,
            onTap: () => setState(() => _level = option.value),
          ),
        const SizedBox(height: 14),
        AppLabeledField(
          label: 'Доступ действует по',
          child: AppPickerField(
            value: _until == null ? null : shortDay(_until),
            placeholder: 'Без ограничения',
            icon: Icons.event_outlined,
            onTap: _pickUntil,
            onClear: _until == null
                ? null
                : () => setState(() => _until = null),
          ),
        ),
        AppLabeledField(
          label: 'Временно отключить по',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppPickerField(
                value: _paused == null ? null : shortDay(_paused),
                placeholder: 'Не отключать',
                icon: Icons.event_outlined,
                onTap: _pickPaused,
                onClear: _paused == null
                    ? null
                    : () => setState(() => _paused = null),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                children: [
                  for (final days in accessPauseDays)
                    TextButton(
                      onPressed: () => _pause(days),
                      child: Text('$days дн.'),
                    ),
                ],
              ),
            ],
          ),
        ),
        AppLabeledField(
          label: 'Комментарий',
          child: AppTextField(
            controller: _note,
            hint: 'Зачем выдаёте доступ…',
            lines: 2,
            maxLength: ruleNoteLimit,
          ),
        ),
        const AppHint(
          'Отключение снимается само, а после срока доступа правило '
          'перестаёт действовать.',
        ),
        if (widget.resetLabel case final label?) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => Navigator.pop<RuleChoice<T>>(context, (
                level: null,
                terms: const RuleTerms(),
              )),
              child: Text(label),
            ),
          ),
        ],
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Сохранить',
      onPrimary: _level == null
          ? null
          : () => Navigator.pop<RuleChoice<T>>(context, (
              level: _level,
              terms: RuleTerms(
                note: _note.text.trim(),
                until: _until,
                suspendedUntil: _paused,
              ),
            )),
      secondaryLabel: 'Отмена',
    ),
  );
}

class _Option<T> extends StatelessWidget {
  const _Option({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final RuleOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      selected: selected,
      child: Opacity(
        opacity: option.enabled ? 1 : 0.45,
        child: Material(
          color: selected
              ? scheme.primary.withValues(alpha: 0.08)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: ValueKey('level-${option.label}'),
            borderRadius: BorderRadius.circular(12),
            onTap: option.enabled ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  AppIcon(
                    option.icon,
                    size: 21,
                    color: context.readableInk(option.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.label,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (option.hint.isNotEmpty) AppHint(option.hint),
                      ],
                    ),
                  ),
                  AppIcon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 21,
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

List<RuleOption<ShareLevel>> shareOptions(
  List<ShareLevel> levels, {
  bool file = false,
  bool locked = false,
}) => [
  for (final level in levels)
    (
      value: level,
      label: level.label,
      hint: file ? fileLevelHint(level) : level.hint,
      icon: shareIcon(level),
      color: shareColor(level),
      enabled: !locked || level == ShareLevel.deny,
    ),
];
