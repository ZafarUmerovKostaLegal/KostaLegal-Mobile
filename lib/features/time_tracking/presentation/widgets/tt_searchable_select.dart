import 'package:flutter/material.dart';
import '../../../../core/text/keyboard_layout.dart';
import '../../../../core/widgets/app_icon.dart';
import '../tt_palette.dart';

typedef TtSelectLabelBuilder<T> = Widget Function(T item);
typedef TtSelectOptionBuilder<T> =
    Widget Function(T item, {required bool selected});

class TtSearchableSelectController {
  VoidCallback? _open;
  VoidCallback? _close;

  void open() => _open?.call();

  void close() => _close?.call();

  void _bind({required VoidCallback open, required VoidCallback close}) {
    _open = open;
    _close = close;
  }

  void _unbind({required VoidCallback open, required VoidCallback close}) {
    if (identical(_open, open)) _open = null;
    if (identical(_close, close)) _close = null;
  }
}

class TtSearchableSelect<T> extends StatefulWidget {
  const TtSearchableSelect({
    super.key,
    required this.items,
    required this.valueOf,
    required this.labelOf,
    required this.searchTextOf,
    required this.onSelected,
    this.value,
    this.controller,
    this.placeholder = 'Выберите…',
    this.emptyListText = 'Нет вариантов',
    this.noMatchText = 'Ничего не найдено',
    this.enabled = true,
    this.groupOf,
    this.selectedBuilder,
    this.optionBuilder,
    this.orphanSelectedBuilder,
    this.maxDropdownHeight = 280,
    this.dense = false,
  });

  final String? value;
  final TtSearchableSelectController? controller;
  final List<T> items;
  final String Function(T item) valueOf;
  final String Function(T item) labelOf;
  final String Function(T item) searchTextOf;
  final String Function(T item)? groupOf;
  final ValueChanged<T> onSelected;
  final String placeholder;
  final String emptyListText;
  final String noMatchText;
  final bool enabled;
  final TtSelectLabelBuilder<T>? selectedBuilder;
  final TtSelectOptionBuilder<T>? optionBuilder;

  final Widget Function(String value)? orphanSelectedBuilder;
  final double maxDropdownHeight;
  final bool dense;

  @override
  State<TtSearchableSelect<T>> createState() => _TtSearchableSelectState<T>();
}

class _TtSearchableSelectState<T> extends State<TtSearchableSelect<T>> {
  final LayerLink _link = LayerLink();
  final TextEditingController _queryCtrl = TextEditingController();
  OverlayEntry? _overlay;
  bool _open = false;
  late final VoidCallback _boundOpen = _openFromController;
  late final VoidCallback _boundClose = _closeFromController;

  T? get _selectedItem {
    final id = widget.value;
    if (id == null || id.isEmpty) return null;
    for (final item in widget.items) {
      if (widget.valueOf(item) == id) return item;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    widget.controller?._bind(open: _boundOpen, close: _boundClose);
  }

  @override
  void didUpdateWidget(covariant TtSearchableSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._unbind(open: _boundOpen, close: _boundClose);
      widget.controller?._bind(open: _boundOpen, close: _boundClose);
    }
    if (!widget.enabled && _open) {
      _close();
    }
  }

  @override
  void dispose() {
    widget.controller?._unbind(open: _boundOpen, close: _boundClose);
    _removeOverlay();
    _queryCtrl.dispose();
    super.dispose();
  }

  void _openFromController() {
    if (!mounted || !widget.enabled || _open) return;
    _openMenu();
  }

  void _closeFromController() {
    if (!mounted || !_open) return;
    _close();
  }

  void _toggle() {
    if (!widget.enabled) return;
    if (_open) {
      _close();
    } else {
      _openMenu();
    }
  }

  void _close() {
    _removeOverlay();
    _queryCtrl.clear();
    if (_open) setState(() => _open = false);
  }

  void _removeOverlay() {
    _overlay?.remove();
    _overlay = null;
  }

  void _openMenu() {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final box = context.findRenderObject() as RenderBox?;
    final width =
        box?.size.width ??
        (MediaQuery.sizeOf(context).width - 40).clamp(260.0, 480.0);
    _queryCtrl.clear();
    _overlay = OverlayEntry(
      builder: (context) => _DropdownOverlay<T>(
        link: _link,
        width: width,
        queryController: _queryCtrl,
        items: widget.items,
        value: widget.value,
        valueOf: widget.valueOf,
        labelOf: widget.labelOf,
        searchTextOf: widget.searchTextOf,
        groupOf: widget.groupOf,
        optionBuilder: widget.optionBuilder,
        emptyListText: widget.emptyListText,
        noMatchText: widget.noMatchText,
        maxHeight: widget.maxDropdownHeight,
        onDismiss: _close,
        onSelected: (item) {
          widget.onSelected(item);
          _close();
        },
      ),
    );
    overlay.insert(_overlay!);
    setState(() => _open = true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _selectedItem;
    final orphanId =
        selected == null && widget.value != null && widget.value!.isNotEmpty
        ? widget.value!
        : null;
    final dense = widget.dense;
    final radius = dense ? 12.0 : 14.0;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(
        color: _open ? scheme.primary : scheme.ttBorder,
        width: _open ? 1.4 : 1,
      ),
    );
    final valueStyle = TextStyle(
      fontWeight: FontWeight.w600,
      fontSize: dense ? 13 : 14,
    );

    return CompositedTransformTarget(
      link: _link,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.enabled ? _toggle : null,
          borderRadius: BorderRadius.circular(radius),
          child: InputDecorator(
            isEmpty: selected == null && orphanId == null,
            decoration: InputDecoration(
              filled: true,
              fillColor: scheme.surface,
              isDense: true,
              contentPadding: dense
                  ? const EdgeInsets.fromLTRB(10, 8, 4, 8)
                  : const EdgeInsets.fromLTRB(14, 12, 8, 12),
              suffixIconConstraints: dense
                  ? const BoxConstraints(minWidth: 32, minHeight: 32)
                  : null,
              border: border,
              enabledBorder: border,
              disabledBorder: border.copyWith(
                borderSide: BorderSide(
                  color: scheme.ttBorder.withValues(alpha: 0.7),
                ),
              ),
              focusedBorder: border,
              suffixIcon: AppIcon(
                _open
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: dense ? 20 : 24,
                color: widget.enabled
                    ? scheme.onSurfaceVariant
                    : scheme.onSurfaceVariant.withValues(alpha: 0.45),
              ),
            ),
            child: selected != null
                ? (widget.selectedBuilder?.call(selected) ??
                      Text(
                        widget.labelOf(selected),
                        maxLines: dense ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: valueStyle,
                      ))
                : orphanId != null
                ? (widget.orphanSelectedBuilder?.call(orphanId) ??
                      Text(
                        orphanId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: valueStyle,
                      ))
                : Text(
                    widget.placeholder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
                      fontWeight: FontWeight.w500,
                      fontSize: dense ? 13 : 14,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _DropdownOverlay<T> extends StatefulWidget {
  const _DropdownOverlay({
    required this.link,
    required this.width,
    required this.queryController,
    required this.items,
    required this.valueOf,
    required this.labelOf,
    required this.searchTextOf,
    required this.onSelected,
    required this.onDismiss,
    required this.emptyListText,
    required this.noMatchText,
    required this.maxHeight,
    this.value,
    this.groupOf,
    this.optionBuilder,
  });

  final LayerLink link;
  final double width;
  final TextEditingController queryController;
  final List<T> items;
  final String? value;
  final String Function(T item) valueOf;
  final String Function(T item) labelOf;
  final String Function(T item) searchTextOf;
  final String Function(T item)? groupOf;
  final TtSelectOptionBuilder<T>? optionBuilder;
  final ValueChanged<T> onSelected;
  final VoidCallback onDismiss;
  final String emptyListText;
  final String noMatchText;
  final double maxHeight;

  @override
  State<_DropdownOverlay<T>> createState() => _DropdownOverlayState<T>();
}

class _DropdownOverlayState<T> extends State<_DropdownOverlay<T>> {
  late final FocusNode _searchFocus;

  @override
  void initState() {
    super.initState();
    _searchFocus = FocusNode();
    widget.queryController.addListener(_onQuery);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    widget.queryController.removeListener(_onQuery);
    _searchFocus.dispose();
    super.dispose();
  }

  void _onQuery() {
    if (mounted) setState(() {});
  }

  List<T> get _filtered {
    final variants = searchVariants(widget.queryController.text);
    if (variants.isEmpty) return widget.items;
    return widget.items
        .where((item) => matchesSearch(widget.searchTextOf(item), variants))
        .toList();
  }

  List<({String? group, List<T> items})> get _sections {
    final filtered = _filtered;
    final groupOf = widget.groupOf;
    if (groupOf == null) {
      return [(group: null, items: filtered)];
    }
    final map = <String, List<T>>{};
    for (final item in filtered) {
      final key = groupOf(item).trim();
      final label = key.isEmpty ? '—' : key;
      map.putIfAbsent(label, () => <T>[]).add(item);
    }
    final keys = map.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return [for (final key in keys) (group: key, items: map[key]!)];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = _filtered;
    final sections = _sections;

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: widget.onDismiss,
          ),
        ),
        CompositedTransformFollower(
          link: widget.link,
          showWhenUnlinked: false,
          offset: const Offset(0, 4),
          targetAnchor: Alignment.bottomLeft,
          followerAnchor: Alignment.topLeft,
          child: Material(
            elevation: 10,
            color: scheme.surface,
            shadowColor: Colors.black26,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: widget.width,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: widget.maxHeight),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
                      child: TextField(
                        controller: widget.queryController,
                        focusNode: _searchFocus,
                        decoration: InputDecoration(
                          hintText: 'Поиск…',
                          isDense: true,
                          prefixIcon: AppIcon(
                            Icons.search_rounded,
                            size: 20,
                            color: scheme.onSurfaceVariant,
                          ),
                          filled: true,
                          fillColor: scheme.surfaceContainerHighest.withValues(
                            alpha: 0.45,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Flexible(
                      child: filtered.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                widget.items.isEmpty
                                    ? widget.emptyListText
                                    : widget.noMatchText,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              shrinkWrap: true,
                              itemCount: _listItemCount(sections),
                              itemBuilder: (context, index) {
                                final entry = _entryAt(sections, index);
                                if (entry.groupHeader != null) {
                                  return Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      10,
                                      14,
                                      4,
                                    ),
                                    child: Text(
                                      entry.groupHeader!.toUpperCase(),
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11,
                                        letterSpacing: 0.35,
                                      ),
                                    ),
                                  );
                                }
                                final item = entry.item;
                                if (item == null) {
                                  return const SizedBox.shrink();
                                }
                                final selected =
                                    widget.value == widget.valueOf(item);
                                return InkWell(
                                  onTap: () => widget.onSelected(item),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    child: DefaultTextStyle.merge(
                                      style: TextStyle(
                                        color: selected
                                            ? scheme.primary
                                            : scheme.onSurface,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                      child:
                                          widget.optionBuilder?.call(
                                            item,
                                            selected: selected,
                                          ) ??
                                          Text(
                                            widget.labelOf(item),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  int _listItemCount(List<({String? group, List<T> items})> sections) {
    var count = 0;
    for (final section in sections) {
      if (section.group != null) count += 1;
      count += section.items.length;
    }
    return count;
  }

  ({String? groupHeader, T? item}) _entryAt(
    List<({String? group, List<T> items})> sections,
    int index,
  ) {
    var cursor = 0;
    for (final section in sections) {
      if (section.group != null) {
        if (cursor == index) {
          return (groupHeader: section.group, item: null);
        }
        cursor += 1;
      }
      for (final item in section.items) {
        if (cursor == index) {
          return (groupHeader: null, item: item);
        }
        cursor += 1;
      }
    }
    return (groupHeader: null, item: null);
  }
}
