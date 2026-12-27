import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart';

import 'corr_logic.dart';
import 'corr_models.dart';

const corrSignatories = [
  'Azizbek Akhmadjonov',
  'Maxim Dogonkin',
  'Nail Hassanov',
  'Vazgen Grigoryan',
];

class CorrLetter extends Equatable {
  const CorrLetter({
    required this.recipient,
    required this.subject,
    required this.text,
    required this.date,
    this.address = '',
    this.attention = '',
    this.signatory = '',
    this.position = '',
  });

  final String recipient;
  final String address;
  final String attention;
  final String subject;
  final String text;
  final DateTime date;
  final String signatory;
  final String position;

  CorrDraft get draft => CorrDraft(counterparty: recipient, subject: subject);

  @override
  List<Object?> get props => [
    recipient,
    address,
    attention,
    subject,
    text,
    date,
    signatory,
    position,
  ];
}

List<String> corrLetterLines(String text) => [
  for (final line in text.split('\n'))
    if (line.trim().isNotEmpty) line.trim(),
];

String corrLetterDate(DateTime day) => DateFormat('d MMMM y', 'ru').format(day);

String corrLetterFileName(CorrLetter letter) {
  final safe = letter.subject
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_')
      .replaceAll(RegExp(r'\s+'), '_');
  final short = String.fromCharCodes(safe.runes.take(60));
  final name = short.isEmpty ? 'письмо' : short;
  return 'ИСХ_${name}_${corrYmd(letter.date)}.docx';
}

String? corrLetterProblem(CorrLetter letter) {
  if (letter.recipient.trim().isEmpty) return 'Укажите получателя';
  if (letter.subject.trim().isEmpty) return 'Укажите тему письма';
  if (letter.text.trim().isEmpty) return 'Напишите текст письма';
  if (letter.signatory.trim().isEmpty) return 'Укажите, кто подписывает';
  return null;
}
