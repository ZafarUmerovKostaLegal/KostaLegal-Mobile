import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_sheet.dart';
import '../domain/equipment_score.dart';
import '../domain/inventory_logic.dart';
import '../domain/inventory_models.dart';
import 'bloc/inventory_cubit.dart';

export '../../../core/widgets/app_controls.dart';

const inventoryRamColor = Color(0xFF7C3AED);
const inventoryMutedColor = Color(0xFF64748B);

Color inventoryTierColor(String code) => switch (code) {
  'A' => const Color(0xFF059669),
  'B' => const Color(0xFF2563EB),
  'C' => const Color(0xFFD97706),
  'D' => const Color(0xFFEA580C),
  _ => inventoryMutedColor,
};

Color inventoryStatusColor(String status) => switch (status) {
  'in_use' => const Color(0xFF1D4ED8),
  'in_stock' => const Color(0xFF15803D),
  'repair' => const Color(0xFFC2410C),
  _ => inventoryMutedColor,
};

extension InventoryContext on BuildContext {
  ColorScheme get invScheme => Theme.of(this).colorScheme;
  InventoryCubit get inventory => read<InventoryCubit>();
  bool get invDark => Theme.of(this).brightness == Brightness.dark;

  Color get invFill =>
      invDark ? invScheme.surfaceContainerHigh : const Color(0xFFF1F5F9);
}

AppTag inventoryStatusTag(String status, String label) =>
    AppTag(label: label, color: inventoryStatusColor(status), dot: true);

Future<T?> showInventorySheet<T>(
  BuildContext context,
  Widget child, {
  bool expand = false,
  bool enableDrag = true,
}) {
  final cubit = context.read<InventoryCubit>();
  return showAppSheet<T>(
    context: context,
    expand: expand,
    enableDrag: enableDrag,
    builder: (_) => BlocProvider.value(value: cubit, child: child),
  );
}

class InventoryChoice<T> extends StatelessWidget {
  const InventoryChoice({
    super.key,
    required this.options,
    required this.isSelected,
    required this.onTap,
    this.colorOf,
  });

  final List<(T, String)> options;
  final bool Function(T value) isSelected;
  final ValueChanged<T> onTap;
  final Color Function(T value)? colorOf;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (value, label) in options)
        _Choice(
          label: label,
          selected: isSelected(value),
          accent: colorOf?.call(value),
          onTap: () => onTap(value),
        ),
    ],
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color? accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.invScheme;
    final fill = accent ?? scheme.primary;
    final ink = accent == null ? scheme.onPrimary : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? fill : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: selected ? fill : scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 46, minHeight: 38),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? ink : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class InventoryScoreTag extends StatelessWidget {
  const InventoryScoreTag({super.key, required this.score});

  final EquipmentScore score;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: score.tier.summary,
    child: AppTag(
      label: score.short,
      color: inventoryTierColor(score.tier.code),
      outlined: !score.exact,
    ),
  );
}

class InventoryAvatar extends StatelessWidget {
  const InventoryAvatar({super.key, required this.person, this.size = 36});

  final InventoryPerson person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = context.invScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: scheme.primary.withValues(alpha: 0.12),
      ),
      child: Text(
        inventoryInitials(person.label),
        style: TextStyle(
          fontSize: size * 0.36,
          height: 1,
          fontWeight: FontWeight.w700,
          color: scheme.primary,
        ),
      ),
    );
  }
}

class InventoryPhoto extends StatefulWidget {
  const InventoryPhoto({
    super.key,
    required this.path,
    required this.placeholder,
    this.fit = BoxFit.cover,
    this.cacheWidth,
  });

  final String path;
  final Widget placeholder;
  final BoxFit fit;
  final int? cacheWidth;

  @override
  State<InventoryPhoto> createState() => _InventoryPhotoState();
}

class _InventoryPhotoState extends State<InventoryPhoto> {
  late Future<Uint8List> _bytes = context.inventory.photo(widget.path);

  @override
  void didUpdateWidget(InventoryPhoto old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _bytes = context.inventory.photo(widget.path);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _bytes,
    builder: (context, snapshot) => snapshot.hasData
        ? Image.memory(
            snapshot.data!,
            fit: widget.fit,
            cacheWidth: widget.cacheWidth,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => widget.placeholder,
          )
        : widget.placeholder,
  );
}

class InventoryThumb extends StatelessWidget {
  const InventoryThumb({super.key, required this.item, this.size = 52});

  final InventoryItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final path = item.photoPath;
    final placeholder = ColoredBox(
      color: context.invFill,
      child: Center(
        child: AppIcon(
          Icons.devices_other_rounded,
          size: size * 0.46,
          color: context.invScheme.onSurfaceVariant.withValues(alpha: 0.7),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox.square(
        dimension: size,
        child: path == null
            ? placeholder
            : InventoryPhoto(
                path: path,
                placeholder: placeholder,
                cacheWidth: (size * 3).round(),
              ),
      ),
    );
  }
}
