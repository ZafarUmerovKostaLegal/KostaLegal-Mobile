import 'package:flutter/material.dart';

import '../../../../core/i18n/app_strings.dart';
import '../widgets/info_page_widgets.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cards = s.helpCards;
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        InfoHero(
          icon: Icons.help_outline_rounded,
          title: s.helpHeroTitle,
          text: s.helpHeroText,
        ),
        const SizedBox(height: 18),
        Text(
          s.helpFaqHeading,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < cards.length; i++) ...[
          InfoContentCardTile(
            card: cards[i],
            index: i,
            questionLabel: s.helpQuestionLabel,
            answerLabel: s.helpAnswerLabel,
          ),
          if (i != cards.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}
