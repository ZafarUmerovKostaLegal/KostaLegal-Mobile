import 'package:flutter/material.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_toolbar_scaffold.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../vacation/presentation/vacation_policy.dart';
import '../../model/faq_content.dart';
import '../widgets/info_page_widgets.dart';

class FaqPage extends StatefulWidget {
  const FaqPage({super.key, this.onOpenSchedule});

  final VoidCallback? onOpenSchedule;

  @override
  State<FaqPage> createState() => _FaqPageState();
}

class _FaqPageState extends State<FaqPage> {
  final _search = TextEditingController();
  final _open = <int>{};
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(int index) => setState(() {
    if (!_open.remove(index)) _open.add(index);
  });

  @override
  Widget build(BuildContext context) {
    final content = faqContent(Localizations.localeOf(context));
    final searching = _query.trim().isNotEmpty;
    final items = matchingFaq(content.items, _query);
    return AppToolbarScaffold(
      toolbar: AppToolbarRow(
        search: AppSearchField(
          controller: _search,
          hint: content.search,
          onChanged: (query) => setState(() => _query = query),
        ),
      ),
      body: ResponsivePageBody(
        edgeToEdge: true,
        child: Builder(
          builder: (context) => ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: PageInsets.list(context),
            children: [
              if (!searching) ...[
                InfoHero(
                  icon: Icons.quiz_outlined,
                  title: content.heroTitle,
                  text: content.heroText,
                ),
                const SizedBox(height: 18),
                _category(context, content),
                const SizedBox(height: 14),
              ],
              if (items.isEmpty)
                AppEmptyState(
                  icon: Icons.search_off_rounded,
                  title: content.empty,
                ),
              for (final item in items)
                _FaqTile(
                  key: ValueKey(item.question),
                  item: item,
                  open:
                      searching || _open.contains(content.items.indexOf(item)),
                  onTap: searching
                      ? null
                      : () => _toggle(content.items.indexOf(item)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _category(BuildContext context, FaqContent content) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              content.title,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            AppTag(label: content.badge, color: scheme.primary),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          content.intro,
          style: TextStyle(
            fontSize: 14.5,
            height: 1.45,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        for (final fact in content.facts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                SizedBox(
                  width: 118,
                  child: Text(
                    fact.value,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: scheme.primary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    fact.label,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        OutlinedButton(
          style: appButtonStyle,
          onPressed: () => showVacationPolicySheet(context),
          child: Text(content.document),
        ),
        if (widget.onOpenSchedule case final open?) ...[
          const SizedBox(height: 8),
          FilledButton(
            style: appButtonStyle,
            onPressed: open,
            child: Text(content.schedule),
          ),
        ],
      ],
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({
    super.key,
    required this.item,
    required this.open,
    required this.onTap,
  });

  final FaqItem item;
  final bool open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          expanded: open,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.question,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: AppIcon(
                          Icons.expand_more_rounded,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.topLeft,
                    child: open
                        ? Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              item.answer,
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : const SizedBox(width: double.infinity),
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
