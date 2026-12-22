import 'package:flutter/material.dart';

import '../../../../core/i18n/app_strings.dart';
import '../widgets/info_page_widgets.dart';

class RulesPage extends StatelessWidget {
  const RulesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cards = s.rulesCards;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        InfoHero(
          icon: Icons.menu_book_outlined,
          title: s.rulesHeroTitle,
          text: s.rulesHeroText,
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < cards.length; i++) ...[
          InfoContentCardTile(card: cards[i], index: i),
          if (i != cards.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}
