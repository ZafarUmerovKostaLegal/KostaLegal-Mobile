import 'package:flutter/widgets.dart';

class FaqFact {
  const FaqFact(this.value, this.label);

  final String value;
  final String label;
}

class FaqItem {
  const FaqItem(this.question, this.answer);

  final String question;
  final String answer;
}

class FaqContent {
  const FaqContent({
    required this.heroTitle,
    required this.heroText,
    required this.search,
    required this.empty,
    required this.document,
    required this.schedule,
    required this.title,
    required this.badge,
    required this.intro,
    required this.facts,
    required this.items,
  });

  final String heroTitle;
  final String heroText;
  final String search;
  final String empty;
  final String document;
  final String schedule;
  final String title;
  final String badge;
  final String intro;
  final List<FaqFact> facts;
  final List<FaqItem> items;
}

FaqContent faqContent(Locale locale) => locale.languageCode == 'en' ? _en : _ru;

String _normalize(String text) =>
    text.toLowerCase().replaceAll('ё', 'е').trim();

List<FaqItem> matchingFaq(List<FaqItem> items, String query) {
  final needle = _normalize(query);
  if (needle.isEmpty) return items;
  return [
    for (final item in items)
      if (_normalize('${item.question} ${item.answer}').contains(needle)) item,
  ];
}

const _ru = FaqContent(
  heroTitle: 'Ответы на частые вопросы',
  heroText:
      'Здесь собраны ответы на вопросы сотрудников о внутренних правилах и процедурах Фирмы.',
  search: 'Поиск по вопросам…',
  empty: 'По вашему запросу ничего не найдено.',
  document: 'Полный текст порядка',
  schedule: 'Перейти в График отпусков',
  title: 'Отпуска',
  badge: 'С 1 января 2027 г.',
  intro:
      'Новый порядок планирования и предоставления ежегодного оплачиваемого отпуска. Он помогает упростить планирование и обеспечить нормальную работу команд в период отсутствия сотрудников.',
  facts: [
    FaqFact('21 день', 'ежегодный оплачиваемый отпуск'),
    FaqFact('14 + 7', 'две части отпуска, без дробления и объединения'),
    FaqFact('30 дней', 'минимальный промежуток между частями'),
    FaqFact('до 1 декабря', 'подача заявки на следующий год'),
    FaqFact('20%', 'максимум сотрудников в отпуске одновременно'),
  ],
  items: [
    FaqItem(
      'С какого момента действует новый порядок?',
      'Новый порядок предоставления отпусков вводится с 1 января 2027 года.',
    ),
    FaqItem(
      'Сколько дней составляет ежегодный оплачиваемый отпуск?',
      'Общая продолжительность ежегодного оплачиваемого отпуска составляет 21 календарный день.',
    ),
    FaqItem(
      'Можно ли разделить отпуск на части по своему усмотрению?',
      'Нет. Ежегодный отпуск предоставляется двумя частями: основная часть — 14 календарных дней и оставшаяся часть — 7 календарных дней. Указанные части дальнейшему дроблению или объединению не подлежат.',
    ),
    FaqItem(
      'Какой должен быть промежуток между частями отпуска?',
      'Между двумя частями отпуска должен быть промежуток не менее 30 календарных дней.',
    ),
    FaqItem(
      'С кем согласовываются даты отпуска?',
      'Даты отпуска согласовываются с курирующим Партнером и вносятся в График отпусков.',
    ),
    FaqItem(
      'Когда и как подавать заявку на отпуск?',
      'Не позднее 1 декабря каждого года заявка на отпуск на следующий календарный год подается через электронную систему Фирмы с указанием желаемых дат обеих частей отпуска. На основании поступивших заявок и с учетом рабочей загрузки формируется и утверждается График отпусков.',
    ),
    FaqItem(
      'Сколько сотрудников может одновременно находиться в отпуске?',
      'Одновременно в отпуске могут находиться не более 20% сотрудников Фирмы и, как правило, не более одного сотрудника одной практики.',
    ),
    FaqItem(
      'Что, если мои желаемые даты совпали с датами коллег?',
      'При совпадении желаемых дат окончательные даты отпусков определяются с учетом рабочей загрузки и необходимости обеспечения непрерывной работы Фирмы и соответствующей практики.',
    ),
    FaqItem(
      'Можно ли изменить даты после утверждения Графика отпусков?',
      'Только в исключительных случаях — по предварительному согласованию между сотрудником и курирующим Партнером. Соответствующие изменения должны быть внесены в электронную систему Фирмы.',
    ),
    FaqItem(
      'Как оформить отсутствие по личным причинам?',
      'Отсутствие на работе по личным причинам, не являющееся ежегодным оплачиваемым отпуском или временной нетрудоспособностью, подтвержденной в установленном порядке, допускается только по предварительному согласованию с курирующим Партнером через электронную систему Фирмы и оформляется как отпуск без сохранения заработной платы.',
    ),
    FaqItem(
      'Что будет, если отсутствовать без согласования?',
      'Отсутствие сотрудника на работе без предварительного согласования с курирующим Партнером может повлечь применение мер дисциплинарной ответственности.',
    ),
    FaqItem(
      'Переносится ли неиспользованный отпуск на следующий год?',
      'Нет. Неиспользованный отпуск не переносится на следующий календарный год — за исключением случаев, когда даты отпуска были изменены в исключительном порядке по согласованию с курирующим Партнером (п. 5 порядка).',
    ),
  ],
);

const _en = FaqContent(
  heroTitle: 'Answers to common questions',
  heroText:
      'Answers to employee questions about the Firm’s internal rules and procedures.',
  search: 'Search questions…',
  empty: 'Nothing matches your search.',
  document: 'Full text (in Russian)',
  schedule: 'Open vacation schedule',
  title: 'Vacation',
  badge: 'From 1 January 2027',
  intro:
      'The new procedure for planning and granting annual paid leave. It simplifies planning and keeps teams running while colleagues are away.',
  facts: [
    FaqFact('21 days', 'annual paid leave'),
    FaqFact('14 + 7', 'two parts, no further splitting or combining'),
    FaqFact('30 days', 'minimum gap between the parts'),
    FaqFact('by 1 Dec', 'request deadline for next year'),
    FaqFact('20%', 'max employees on leave at once'),
  ],
  items: [
    FaqItem(
      'When does the new procedure take effect?',
      'The new leave procedure takes effect on 1 January 2027.',
    ),
    FaqItem(
      'How long is annual paid leave?',
      'Annual paid leave is 21 calendar days in total.',
    ),
    FaqItem(
      'Can I split my leave however I like?',
      'No. Annual leave is granted in two parts: a main part of 14 calendar days and a remaining part of 7 calendar days. These parts cannot be split further or combined.',
    ),
    FaqItem(
      'How much time must pass between the two parts?',
      'There must be at least 30 calendar days between the two parts of the leave.',
    ),
    FaqItem(
      'Who approves my leave dates?',
      'Leave dates are agreed with your supervising Partner and entered into the Vacation schedule.',
    ),
    FaqItem(
      'When and how do I submit a leave request?',
      'By 1 December each year, submit a leave request for the next calendar year through the Firm’s electronic system, stating the desired dates of both parts. The Vacation schedule is drawn up and approved based on the requests received and the workload.',
    ),
    FaqItem(
      'How many employees can be on leave at the same time?',
      'No more than 20% of the Firm’s employees may be on leave at the same time and, as a rule, no more than one employee per practice.',
    ),
    FaqItem(
      'What if my preferred dates overlap with colleagues?',
      'If preferred dates overlap, final dates are set based on workload and the need to keep the Firm and the relevant practice running without interruption.',
    ),
    FaqItem(
      'Can I change dates after the Vacation schedule is approved?',
      'Only in exceptional cases, by prior agreement between the employee and the supervising Partner. The changes must be entered into the Firm’s electronic system.',
    ),
    FaqItem(
      'How do I take time off for personal reasons?',
      'Absence for personal reasons that is neither annual paid leave nor duly confirmed temporary incapacity is allowed only with prior approval of the supervising Partner through the Firm’s electronic system, and is recorded as unpaid leave.',
    ),
    FaqItem(
      'What happens if I am absent without approval?',
      'Absence without prior approval of the supervising Partner may result in disciplinary action.',
    ),
    FaqItem(
      'Does unused leave carry over to the next year?',
      'No. Unused leave does not carry over to the next calendar year, except where leave dates were changed in an exceptional case by agreement with the supervising Partner (item 5 of the procedure).',
    ),
  ],
);
