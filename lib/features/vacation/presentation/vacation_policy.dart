import 'package:flutter/material.dart';

import '../../../core/platform/app_platform.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_sheet.dart';

import 'vacation_ui.dart';

const _policyFacts = [
  ('21 день', 'ежегодный отпуск'),
  ('14 + 7', 'две части'),
  ('30 дней', 'между частями'),
  ('до 1 дек.', 'заявка на год'),
  ('≤ 20%', 'в отпуске одновременно'),
];

const _policyItems = [
  (
    'Продолжительность отпуска',
    'Общая продолжительность ежегодного оплачиваемого отпуска составляет 21 '
        'календарный день.',
  ),
  (
    'Две части: 14 + 7 дней',
    'Ежегодный отпуск предоставляется с разделением на две части: (а) основная '
        'часть — 14 календарных дней; и (б) оставшаяся часть — 7 календарных '
        'дней. Указанные части отпуска дальнейшему дроблению или объединению не '
        'подлежат. Между двумя частями отпуска должен быть промежуток не менее '
        '30 календарных дней. Даты отпуска согласовываются с курирующим '
        'Партнером и вносятся в График отпусков.',
  ),
  (
    'Заявка до 1 декабря',
    'Не позднее 1 декабря каждого года сотрудники подают через электронную '
        'систему Фирмы заявку на отпуск на следующий календарный год с '
        'указанием желаемых дат обеих частей отпуска. На основании поступивших '
        'заявок и с учетом рабочей загрузки формируется и утверждается График '
        'отпусков.',
  ),
  (
    'Не более 20% сотрудников одновременно',
    'При формировании Графика отпусков применяется следующий принцип: '
        'одновременно в отпуске могут находиться не более 20% сотрудников Фирмы '
        'и, как правило, не более одного сотрудника одной практики. При '
        'совпадении желаемых дат окончательные даты отпусков определяются с '
        'учетом рабочей загрузки и необходимости обеспечения непрерывной работы '
        'Фирмы и соответствующей практики.',
  ),
  (
    'Перенос согласованных дат',
    'В исключительных случаях даты отпуска, предусмотренные утвержденным '
        'Графиком отпусков, могут быть изменены по предварительному '
        'согласованию между сотрудником и курирующим Партнером. Соответствующие '
        'изменения должны быть внесены в электронную систему Фирмы.',
  ),
  (
    'Отсутствие по личным причинам',
    'Отсутствие на работе по личным причинам, не являющееся ежегодным '
        'оплачиваемым отпуском или временной нетрудоспособностью, '
        'подтвержденной в установленном порядке, допускается только по '
        'предварительному согласованию с курирующим Партнером через '
        'электронную систему Фирмы и оформляется как отпуск без сохранения '
        'заработной платы.',
  ),
  (
    'Отсутствие без согласования',
    'Отсутствие сотрудника на работе без предварительного согласования с '
        'курирующим Партнером может повлечь применение мер дисциплинарной '
        'ответственности.',
  ),
  (
    'Неиспользованный отпуск',
    'За исключением случаев указанных в п.5 выше, неиспользованный отпуск не '
        'переносится на следующий календарный год.',
  ),
];

const _warnItem = 7;

Future<void> showVacationPolicySheet(BuildContext context) {
  return showAppSheet<void>(
    context: context,
    expand: true,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AppSheetLayout(
        header: const AppSheetHeader(
          icon: Icons.policy_outlined,
          caption: 'График отпусков',
          title: 'Порядок предоставления отпусков',
        ),
        bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        footer: const AppSheetCancelButton(label: 'Понятно'),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: vacationSoft(context, scheme.primary),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Действует с 1 января 2027 г.',
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (value, label) in _policyFacts)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          value,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < _policyItems.length; i++) ...[
              _PolicyItem(
                number: i + 1,
                title: _policyItems[i].$1,
                body: _policyItems[i].$2,
                warn: i + 1 == _warnItem,
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 6),
            Text(
              'Просим учитывать новый порядок при планировании отпусков и '
              'своевременно вносить желаемые даты обеих частей отпуска в '
              'электронную систему Фирмы.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    },
  );
}

class _PolicyItem extends StatelessWidget {
  const _PolicyItem({
    required this.number,
    required this.title,
    required this.body,
    required this.warn,
  });

  final int number;
  final String title;
  final String body;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = warn ? scheme.error : scheme.primary;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: VacationCard(
        padding: EdgeInsets.zero,
        color: warn ? vacationSoft(context, scheme.error) : null,
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          trailing: AppPlatform.isCupertino
              ? const AppIcon(Icons.expand_more_rounded, size: 20)
              : null,
          childrenPadding: const EdgeInsets.fromLTRB(52, 0, 16, 14),
          leading: CircleAvatar(
            radius: 14,
            backgroundColor: vacationSoft(context, color),
            child: Text(
              '$number',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          expandedAlignment: Alignment.centerLeft,
          children: [Text(body, style: const TextStyle(fontSize: 13.5))],
        ),
      ),
    );
  }
}
