import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/tt_report_logic.dart';
import '../../domain/tt_report_period.dart';
import '../bloc/tt_report_preview_cubit.dart';
import '../tt_report_ui.dart';

class TtPreviewFooter extends StatelessWidget {
  const TtPreviewFooter({
    super.key,
    required this.state,
    required this.stage,
    required this.onSubmit,
    required this.onSign,
    required this.onPickProject,
  });

  final TtReportPreviewState state;
  final TtReviewStage stage;
  final VoidCallback? onSubmit;
  final VoidCallback onSign;
  final VoidCallback onPickProject;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final totals = TtEntryTotals.of(state.visibleEntries);
    final money = ttMoneyLine(totals.amounts);
    final action = _action(
      appButtonStyle.merge(
        ButtonStyle(
          textStyle: WidgetStatePropertyAll(
            Theme.of(context).textTheme.labelLarge?.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 14),
          ),
        ),
      ),
    );
    if (!state.showsEntries && action == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        10 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (state.showsEntries)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    [
                      if (money.isNotEmpty) money,
                      ttFormatHours(totals.hours),
                    ].join(' · '),
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  AppHint(
                    [
                      ttPlural(
                        state.visibleEntries.length,
                        'запись',
                        'записи',
                        'записей',
                      ),
                      if (totals.billableHours != totals.hours)
                        'к оплате\u00A0${ttFormatHours(totals.billableHours).replaceAll(' ', '\u00A0')}',
                    ].join(' · '),
                  ),
                ],
              ),
            ),
          if (action != null) ...[
            const SizedBox(width: 12),
            Flexible(
              child: FittedBox(fit: BoxFit.scaleDown, child: action),
            ),
          ],
        ],
      ),
    );
  }

  Widget? _action(ButtonStyle style) {
    if (state.project == null) {
      return onSubmit == null || !state.showsEntries
          ? null
          : OutlinedButton(
              onPressed: onPickProject,
              style: style,
              child: const Text('Выбрать проект'),
            );
    }
    if (!state.reviewLoaded) return null;
    return switch (stage) {
      TtReviewStage.none =>
        onSubmit == null
            ? null
            : FilledButton.icon(
                onPressed: state.busy ? null : onSubmit,
                style: style,
                icon: const AppIcon(Icons.send_outlined, size: 17),
                label: const Text('На согласование'),
              ),
      TtReviewStage.needsMySignature => FilledButton.icon(
        onPressed: state.busy ? null : onSign,
        style: style,
        icon: const AppIcon(Icons.draw_outlined, size: 17),
        label: const Text('Подписать'),
      ),
      _ => AppTag(label: ttReviewStageLabel(stage), color: ttStageColor(stage)),
    };
  }
}
