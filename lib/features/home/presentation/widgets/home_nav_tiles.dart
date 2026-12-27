import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/press_scale.dart';
import '../../../../core/platform/app_platform.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/i18n/app_strings.dart';
import '../../../../core/shell/app_nav_config.dart';
import '../../../kosta_daily/presentation/chat_unread_controller.dart';
import '../../domain/hub_tile_order_repository.dart';
import '../../model/hub_sections.dart';
import '../../model/hub_tile.dart';

class HomeNavTiles extends StatefulWidget {
  const HomeNavTiles({
    super.key,
    required this.tiles,
    required this.tileOrder,
    this.reorderable = true,
    this.onOpen,
  });

  final List<HubNavTile> tiles;
  final HubTileOrderRepository tileOrder;
  final bool reorderable;
  final ValueChanged<HubNavTile>? onOpen;

  @override
  State<HomeNavTiles> createState() => _HomeNavTilesState();
}

class _HomeNavTilesState extends State<HomeNavTiles> {
  final Map<String, List<String>> _customOrders = {};

  @override
  void initState() {
    super.initState();
    for (final section in hubSections) {
      final stored = widget.tileOrder.load(section.id.name);
      if (stored != null) _customOrders[section.id.name] = stored;
    }
  }

  Future<void> _onReorder(
    HubSectionId sectionId,
    List<HubNavTile> tiles,
  ) async {
    final ids = tiles.map((tile) => tile.id).toList(growable: false);
    setState(() => _customOrders[sectionId.name] = ids);
    await widget.tileOrder.save(sectionId.name, ids);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tiles.isEmpty) return const SizedBox.shrink();
    final sectioned = buildHubSections(
      widget.tiles,
      customOrders: _customOrders,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sectioned.length; i++) ...[
          if (i > 0) const SizedBox(height: 20),
          _HubSectionBlock(
            section: sectioned[i].section,
            tiles: sectioned[i].tiles,
            reorderable: widget.reorderable,
            onOpen: widget.onOpen ?? (tile) => context.push(tile.path),
            onReorder: (tiles) => _onReorder(sectioned[i].section.id, tiles),
          ),
        ],
      ],
    );
  }
}

class _HubSectionBlock extends StatelessWidget {
  const _HubSectionBlock({
    required this.section,
    required this.tiles,
    required this.reorderable,
    required this.onOpen,
    required this.onReorder,
  });

  final HubSectionDef section;
  final List<HubNavTile> tiles;
  final bool reorderable;
  final ValueChanged<HubNavTile> onOpen;
  final ValueChanged<List<HubNavTile>> onReorder;

  void _moveTile(HubNavTile from, HubNavTile to) {
    if (from.id == to.id) return;
    final next = List<HubNavTile>.of(tiles);
    final fromIndex = next.indexWhere((tile) => tile.id == from.id);
    final toIndex = next.indexWhere((tile) => tile.id == to.id);
    if (fromIndex < 0 || toIndex < 0) return;
    final item = next.removeAt(fromIndex);
    next.insert(toIndex, item);
    onReorder(next);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark
        ? Color.lerp(section.accent, Colors.white, 0.18)!
        : section.accent;
    final accentSoft = isDark
        ? Color.lerp(accent, scheme.surface, 0.86)!
        : section.accentSoft;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10, left: 2),
          child: Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppStrings.of(context).sectionTitle(section.id.name),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.1,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              Text(
                '${tiles.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth >= 760
                ? 4
                : constraints.maxWidth >= 520
                ? 3
                : 2;
            final gap = 8.0;
            final tileWidth =
                (constraints.maxWidth - gap * (crossAxisCount - 1)) /
                crossAxisCount;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final tile in tiles)
                  SizedBox(
                    width: tileWidth,
                    height: 108,
                    child: reorderable
                        ? _ReorderableHubTile(
                            key: ValueKey(tile.id),
                            tile: tile,
                            accent: accent,
                            accentSoft: accentSoft,
                            onOpen: onOpen,
                            onAccept: (dragged) => _moveTile(dragged, tile),
                          )
                        : _HubTileCard(
                            key: ValueKey(tile.id),
                            tile: tile,
                            accent: accent,
                            accentSoft: accentSoft,
                            onOpen: onOpen,
                          ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ReorderableHubTile extends StatelessWidget {
  const _ReorderableHubTile({
    super.key,
    required this.tile,
    required this.accent,
    required this.accentSoft,
    required this.onOpen,
    required this.onAccept,
  });

  final HubNavTile tile;
  final Color accent;
  final Color accentSoft;
  final ValueChanged<HubNavTile> onOpen;
  final ValueChanged<HubNavTile> onAccept;

  @override
  Widget build(BuildContext context) {
    return LongPressDraggable<HubNavTile>(
      data: tile,
      hapticFeedbackOnStart: true,
      onDragStarted: HapticFeedback.selectionClick,
      maxSimultaneousDrags: 1,
      feedback: Material(
        color: Colors.transparent,
        elevation: 8,
        borderRadius: BorderRadius.circular(_tileRadius),
        child: SizedBox(
          width: MediaQuery.sizeOf(context).width * 0.42,
          height: 108,
          child: Opacity(
            opacity: 0.92,
            child: _HubTileCard(
              tile: tile,
              accent: accent,
              accentSoft: accentSoft,
              onOpen: onOpen,
              dragging: true,
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.35,
        child: _HubTileCard(
          tile: tile,
          accent: accent,
          accentSoft: accentSoft,
          onOpen: onOpen,
        ),
      ),
      child: DragTarget<HubNavTile>(
        onWillAcceptWithDetails: (details) => details.data.id != tile.id,
        onAcceptWithDetails: (details) => onAccept(details.data),
        builder: (context, candidate, rejected) {
          final hovering = candidate.isNotEmpty;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_tileRadius),
              boxShadow: hovering
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.22),
                        blurRadius: 0,
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
            child: _HubTileCard(
              tile: tile,
              accent: accent,
              accentSoft: accentSoft,
              onOpen: onOpen,
              highlighted: hovering,
            ),
          );
        },
      ),
    );
  }
}

class _HubTileCard extends StatefulWidget {
  const _HubTileCard({
    super.key,
    required this.tile,
    required this.accent,
    required this.accentSoft,
    required this.onOpen,
    this.highlighted = false,
    this.dragging = false,
  });

  final HubNavTile tile;
  final Color accent;
  final Color accentSoft;
  final ValueChanged<HubNavTile> onOpen;
  final bool highlighted;
  final bool dragging;

  @override
  State<_HubTileCard> createState() => _HubTileCardState();
}

double get _tileRadius => AppPlatform.isCupertino ? 24 : 14;

class _HubTileCardState extends State<_HubTileCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tile = widget.tile;
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final active = _pressed || widget.highlighted || widget.dragging;

    return PressScale(
      enabled: !widget.dragging,
      child: Material(
        color: scheme.surface,
        elevation: widget.dragging ? 6 : 0,
        shadowColor: Colors.black.withValues(alpha: 0.18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_tileRadius),
          side: AppPlatform.isCupertino && !widget.highlighted
              ? BorderSide.none
              : BorderSide(
                  color: active
                      ? Color.lerp(widget.accent, scheme.outlineVariant, 0.4)!
                      : scheme.outlineVariant.withValues(
                          alpha: isDark ? 0.75 : 0.9,
                        ),
                ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(_tileRadius),
          onTap: widget.dragging ? null : () => widget.onOpen(tile),
          onHighlightChanged: widget.dragging
              ? null
              : (value) => setState(() => _pressed = value),
          child: Padding(
            padding: EdgeInsets.all(AppPlatform.isCupertino ? 14 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: widget.accentSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: AppIcon(tile.icon, size: 18, color: widget.accent),
                    ),
                    const Spacer(),
                    if (tile.id == AppNavId.kostaDaily.name)
                      Consumer<ChatUnreadController>(
                        builder: (context, unread, _) {
                          if (unread.total <= 0) {
                            return const SizedBox.shrink();
                          }
                          return Container(
                            constraints: const BoxConstraints(minWidth: 20),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: widget.accent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              unread.total > 99 ? '99+' : '${unread.total}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: scheme.onPrimary,
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                      tile.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      softWrap: true,
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        letterSpacing: -0.15,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
