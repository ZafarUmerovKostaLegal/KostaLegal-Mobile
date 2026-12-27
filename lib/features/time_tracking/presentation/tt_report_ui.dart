import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/widgets/adaptive_controls.dart';
import '../../../core/layout/responsive_layout.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_controls.dart';
import '../domain/entities/tt_report_models.dart';
import '../domain/tt_report_logic.dart';
import '../domain/tt_report_period.dart';

const double ttReportGutter = 12;

const ttReportGreen = Color(0xFF15803D);
const ttReportAmber = Color(0xFFB45309);
const ttReportRed = Color(0xFFDC2626);
const ttReportBlue = Color(0xFF2563EB);

typedef TtReportFileSaver = Future<bool> Function(TtReportFile file);

Future<bool> saveTtReportFile(TtReportFile file) async =>
    await FilePicker.saveFile(
      fileName: file.name,
      bytes: Uint8List.fromList(file.bytes),
    ) !=
    null;

Future<void> exportTtReport(
  BuildContext context,
  Future<TtReportFile?> request,
  TtReportFileSaver save,
) async {
  final file = await request;
  if (file == null) return;
  try {
    final saved = await save(file);
    if (saved && context.mounted) context.showAppMessage('Файл сохранён');
  } catch (_) {
    if (context.mounted) context.showAppMessage('Не удалось сохранить файл');
  }
}

Color ttPriorityColor(TtReviewPriority priority) => switch (priority) {
  TtReviewPriority.red => ttReportRed,
  TtReviewPriority.yellow => ttReportAmber,
  TtReviewPriority.green => ttReportGreen,
};

Color ttStageColor(TtReviewStage stage) => switch (stage) {
  TtReviewStage.none => const Color(0xFF64748B),
  TtReviewStage.sent || TtReviewStage.partial => ttReportAmber,
  TtReviewStage.needsMySignature => ttReportRed,
  TtReviewStage.signed || TtReviewStage.confirmed => ttReportGreen,
};

Color? ttScopeColor(String hex) {
  final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  return hex.length == 7 && value != null ? Color(0xFF000000 | value) : null;
}

String ttPeriodLabel(String from, String to) {
  if (from == to) return ttFormatShortIso(from, withYear: true);
  final sameYear =
      from.length >= 4 && to.length >= 4 && from.startsWith(to.substring(0, 4));
  return '${ttFormatShortIso(from, withYear: !sameYear)} — '
      '${ttFormatShortIso(to, withYear: true)}';
}

String ttMomentLabel(String iso) {
  final at = DateTime.tryParse(iso)?.toLocal();
  if (at == null) return '';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(at.day)}.${two(at.month)}.${at.year}, '
      '${two(at.hour)}:${two(at.minute)}';
}

String ttPlural(int n, String one, String few, String many) {
  final mod100 = n % 100;
  final mod10 = n % 10;
  if (mod100 >= 11 && mod100 <= 14) return '$n $many';
  if (mod10 == 1) return '$n $one';
  if (mod10 >= 2 && mod10 <= 4) return '$n $few';
  return '$n $many';
}

String ttMoneyLine(Map<String, double> amounts) => [
  for (final MapEntry(:key, :value) in amounts.entries)
    ttFormatMoney(value, key),
].join(' · ');

class TtPeople {
  const TtPeople(this.users);

  final Map<int, TtReportFilterUser> users;

  String name(int id) => users[id]?.displayName ?? 'Сотрудник #$id';

  String initials(int id) {
    final user = users[id];
    if (user == null) return '?';
    return user.initials.isEmpty ? ttInitials(user.displayName) : user.initials;
  }

  Widget avatar(int id, {double size = 30}) =>
      AppAvatar(initials: initials(id), hue: ttHue(id), size: size);
}

double ttHue(int id) => (id * 47 % 360).toDouble();

class TtReportSurface extends StatelessWidget {
  const TtReportSurface({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.accent,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stripe = accent;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: stripe == null
                ? null
                : Border(left: BorderSide(color: stripe, width: 5)),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class TtLoadingBlock extends StatelessWidget {
  const TtLoadingBlock({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 56),
    child: Center(child: AppSpinner()),
  );
}

class TtReportFailure extends StatelessWidget {
  const TtReportFailure({super.key, required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AppEmptyState(
    icon: Icons.cloud_off_rounded,
    title: 'Не удалось загрузить',
    text: text,
    action: FilledButton.tonal(
      onPressed: onRetry,
      style: appButtonStyle,
      child: const Text('Повторить'),
    ),
  );
}

class TtMoreButton extends StatelessWidget {
  const TtMoreButton({super.key, required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: OutlinedButton(
      onPressed: busy ? null : onPressed,
      style: appButtonStyle,
      child: busy
          ? const SizedBox.square(
              dimension: 18,
              child: AppSpinner(strokeWidth: 2),
            )
          : const Text('Загрузить ещё'),
    ),
  );
}

class TtChipStrip extends StatelessWidget {
  const TtChipStrip({
    super.key,
    required this.children,
    this.padding,
    this.bleed = 0,
  });

  final List<Widget> children;
  final EdgeInsets? padding;
  final double bleed;

  @override
  Widget build(BuildContext context) {
    final strip = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding ?? EdgeInsets.symmetric(horizontal: bleed),
      child: Row(
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            child,
          ],
        ],
      ),
    );
    return bleed == 0 ? strip : EdgeBleed(extent: bleed, child: strip);
  }
}

class TtPill extends StatelessWidget {
  const TtPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dot,
    this.badge,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dot;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = selected ? scheme.onPrimary : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? scheme.primary : scheme.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8.5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dot != null) ...[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: selected ? ink : dot,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    '$badge',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: ink.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
