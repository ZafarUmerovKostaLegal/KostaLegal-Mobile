import 'package:flutter/material.dart';

import '../../../../../../core/widgets/app_icon.dart';
import '../../../../domain/entities/chat_entities.dart';
import '../../core/format.dart';

class PollCard extends StatelessWidget {
  const PollCard({
    super.key,
    required this.poll,
    required this.fg,
    required this.meta,
    required this.accent,
    required this.onVote,
    this.onClose,
    this.textScale = 1,
  });

  final ChatPoll poll;
  final Color fg;
  final Color meta;
  final Color accent;
  final double textScale;
  final ValueChanged<int> onVote;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final note = poll.explanation;
    final small = TextStyle(color: meta, fontSize: 12.5);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BoardHeading(
          label: poll.isQuiz ? 'Викторина' : 'Опрос',
          status: poll.isClosed ? 'Завершён' : null,
          accent: accent,
          meta: meta,
        ),
        const SizedBox(height: 4),
        Text(
          poll.question,
          style: TextStyle(
            color: fg,
            fontSize: 16 * textScale,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 8),
        for (final option in poll.options)
          _PollOption(
            poll: poll,
            option: option,
            fg: fg,
            meta: meta,
            accent: accent,
            onTap: poll.isClosed ? null : () => onVote(option.index),
          ),
        const SizedBox(height: 2),
        Text(
          [
            plural(poll.totalVotes, 'голос', 'голоса', 'голосов'),
            if (poll.allowsMultiple) 'несколько ответов',
            if (poll.isAnonymous) 'анонимно',
          ].join(' · '),
          style: small,
        ),
        if (note != null && poll.showsResults)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(note, style: TextStyle(color: fg, fontSize: 14)),
          ),
        if (onClose != null && !poll.isClosed)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: accent,
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onClose,
            child: Text(
              poll.isQuiz ? 'Завершить викторину' : 'Завершить опрос',
            ),
          ),
      ],
    );
  }
}

class BoardHeading extends StatelessWidget {
  const BoardHeading({
    super.key,
    required this.label,
    required this.accent,
    required this.meta,
    this.status,
  });

  final String label;
  final String? status;
  final Color accent;
  final Color meta;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: TextStyle(
          color: accent,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      if (status != null) ...[
        const SizedBox(width: 8),
        Text(status!, style: TextStyle(color: meta, fontSize: 12.5)),
      ],
    ],
  );
}

class _PollOption extends StatelessWidget {
  const _PollOption({
    required this.poll,
    required this.option,
    required this.fg,
    required this.meta,
    required this.accent,
    required this.onTap,
  });

  final ChatPoll poll;
  final ChatPollOption option;
  final Color fg;
  final Color meta;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final results = poll.showsResults;
    final mine = poll.myVotes.contains(option.index);
    final correct = results && poll.isCorrect(option);
    final mistake = results && poll.isMistake(option);
    final tone = mistake
        ? Theme.of(context).colorScheme.error
        : correct
        ? const Color(0xFF2E7D32)
        : accent;
    final icon = mistake
        ? Icons.close_rounded
        : correct || mine
        ? Icons.check_rounded
        : null;
    final radius = BorderRadius.circular(10);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: onTap != null,
        selected: mine,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: ClipRRect(
              borderRadius: radius,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fg.withValues(alpha: 0.05),
                  borderRadius: radius,
                  border: Border.all(
                    color: mine || correct
                        ? tone.withValues(alpha: 0.6)
                        : fg.withValues(alpha: 0.12),
                  ),
                ),
                child: Stack(
                  children: [
                    if (results)
                      Positioned.fill(
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: poll.shareOf(option).clamp(0.0, 1.0),
                          child: ColoredBox(
                            color: tone.withValues(alpha: 0.18),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      child: Row(
                        children: [
                          if (icon != null) ...[
                            AppIcon(icon, size: 16, color: tone),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              option.text,
                              style: TextStyle(color: fg, fontSize: 15),
                            ),
                          ),
                          if (results && option.votes > 0) ...[
                            const SizedBox(width: 8),
                            Text(
                              '${option.votes}',
                              style: TextStyle(
                                color: meta,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
