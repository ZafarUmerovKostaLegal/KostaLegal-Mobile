import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/i18n/app_strings.dart';
import '../../../../core/widgets/glass_surface.dart';

const double kHomeSearchBarHeight = 48;
const double kHomeSearchBarMargin = 12;
const double _kHomeSearchBarRadius = 14;
const double _kHomeSearchBarMaxWidth = 560;

class HomeSearchBar extends StatelessWidget {
  const HomeSearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.filterActive,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
    required this.onFilter,
    this.onCreate,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool filterActive;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  final VoidCallback onFilter;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        const Positioned.fill(child: BottomFade()),
        Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            24,
            16,
            kHomeSearchBarMargin + bottomInset,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: _kHomeSearchBarMaxWidth,
            ),
            child: BackdropGroup(
              child: Row(
                children: [
                  _GlassButton(
                    iconBuilder: (color) => AppIcon(
                      Icons.filter_list_rounded,
                      size: 24,
                      color: color,
                    ),
                    tooltip: strings.hubFilter,
                    active: filterActive,
                    onTap: onFilter,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SearchField(
                      controller: controller,
                      focusNode: focusNode,
                      onChanged: onChanged,
                      onSubmitted: onSubmitted,
                      onClear: onClear,
                    ),
                  ),
                  if (onCreate != null) ...[
                    const SizedBox(width: 10),
                    AppFab(
                      heroTag: null,
                      tooltip: strings.hubCreate,
                      onPressed: onCreate,
                      child: const AppIcon(Icons.add_rounded, size: 24),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.iconBuilder,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final Widget Function(Color color) iconBuilder;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GlassSurface(
      height: kHomeSearchBarHeight,
      width: kHomeSearchBarHeight,
      radius: _kHomeSearchBarRadius,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Badge(
          isLabelVisible: active,
          smallSize: 8,
          backgroundColor: scheme.primary,
          child: iconBuilder(active ? scheme.primary : scheme.onSurface),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    return TextFieldTapRegion(
      child: GlassSurface(
        height: kHomeSearchBarHeight,
        radius: _kHomeSearchBarRadius,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: focusNode.requestFocus,
          child: Row(
            children: [
              SizedBox(
                width: 48,
                child: AppIcon(
                  Icons.search_rounded,
                  size: 22,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  onChanged: onChanged,
                  onSubmitted: onSubmitted,
                  onTapOutside: (_) => focusNode.unfocus(),
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurface,
                  ),
                  decoration: InputDecoration(
                    hintText: strings.hubSearchHint,
                    hintMaxLines: 1,
                    hintStyle: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.only(right: 12),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: strings.hubSearchClear,
                        onPressed: onClear,
                        icon: AppIcon(
                          Icons.close_rounded,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
