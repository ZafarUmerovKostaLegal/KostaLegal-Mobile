import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../tt_palette.dart';

class ClosedDaysLegend extends StatelessWidget {
  const ClosedDaysLegend({
    super.key,
    required this.canOverride,
    required this.onTap,
  });

  final bool canOverride;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 3, 14, 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: scheme.ttClosedSoft,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: scheme.ttClosedBorder),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  canOverride
                      ? 'Закрытые дни, вам правки доступны'
                      : 'Закрытые дни, правки недоступны',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    color: scheme.ttTextMuted,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              AppIcon(
                Icons.info_outline_rounded,
                size: 13,
                color: scheme.ttTextMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showClosedDaysInfo(
  BuildContext context, {
  required bool weekSubmitted,
  required bool canOverride,
  VoidCallback? onUnlocked,
}) {
  final scheme = Theme.of(context).colorScheme;
  final paragraphs = [
    'Отчётная неделя длится с субботы по пятницу и закрывается в ближайший '
        'понедельник в 12:00 по Ташкенту.',
    if (weekSubmitted) 'Выбранная неделя уже сдана, поэтому она тоже закрыта.',
    canOverride
        ? 'У вас есть право добавлять и менять записи в закрытых днях.'
        : 'Записи за закрытые дни можно смотреть, но нельзя добавлять, '
              'изменять и удалять.',
    if (onUnlocked != null)
      'Руководитель может открыть вам этот день на 24 часа. Если он уже '
          'это сделал, нажмите «Мне открыли день» и внесите правки.',
  ];
  return showAppSheet<void>(
    context: context,
    builder: (ctx) => AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.lock_outline_rounded,
        iconColor: scheme.ttOnClosedSoft,
        title: 'Почему дни жёлтые',
        onClose: () => Navigator.of(ctx).pop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, text) in paragraphs.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
      footer: onUnlocked == null
          ? const AppSheetCancelButton(label: 'Понятно')
          : AppSheetFooterButtons(
              primaryLabel: 'Мне открыли день',
              secondaryLabel: 'Назад',
              primaryFlex: 2,
              onPrimary: () {
                Navigator.of(ctx).pop();
                onUnlocked();
              },
            ),
    ),
  );
}
