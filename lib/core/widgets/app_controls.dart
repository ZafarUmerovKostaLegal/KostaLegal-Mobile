import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'adaptive_controls.dart';
import 'app_icon.dart';
import '../platform/app_platform.dart';
import 'app_sheet.dart';

extension AppControlsContext on BuildContext {
  void showAppMessage(String text) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );

  Color readableInk(Color color) => Theme.of(this).brightness == Brightness.dark
      ? Color.lerp(color, Colors.white, 0.45)!
      : color;
}

ButtonStyle get appButtonStyle => ButtonStyle(
  shape: WidgetStatePropertyAll(
    AppPlatform.isCupertino
        ? const StadiumBorder()
        : const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
  ),
);

InputDecoration appInputDecoration(
  BuildContext context,
  String hint, {
  Widget? suffix,
  IconData? icon,
}) {
  final cupertino = AppPlatform.isCupertino;
  final scheme = Theme.of(context).colorScheme;
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(cupertino ? 14 : 12),
        borderSide: cupertino
            ? BorderSide.none
            : BorderSide(color: color, width: width),
      );
  OutlineInputBorder errorBorder(double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(cupertino ? 14 : 12),
    borderSide: BorderSide(color: scheme.error, width: width),
  );
  return InputDecoration(
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: cupertino
        ? Theme.of(context).inputDecorationTheme.fillColor
        : scheme.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
    prefixIcon: icon == null ? null : AppIcon(icon, size: 19),
    prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    suffixIcon: suffix,
    suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 40),
    border: border(scheme.outlineVariant),
    enabledBorder: border(scheme.outlineVariant),
    disabledBorder: border(scheme.outlineVariant.withValues(alpha: 0.6)),
    focusedBorder: border(scheme.primary, 1.4),
    errorBorder: errorBorder(1),
    focusedErrorBorder: errorBorder(1.4),
    errorMaxLines: 2,
    hintStyle: TextStyle(
      fontSize: cupertino ? 16 : 14,
      fontWeight: cupertino ? FontWeight.w400 : FontWeight.w500,
      color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
    ),
  );
}

class GlassControls extends InheritedWidget {
  const GlassControls({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassControls>() != null;

  @override
  bool updateShouldNotify(GlassControls oldWidget) => false;
}

class AppSearchSurface extends StatelessWidget {
  const AppSearchSurface({super.key, required this.child, this.dense = false});

  final Widget child;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final cupertino = AppPlatform.isCupertino;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TextFieldTapRegion(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: switch ((cupertino, dark)) {
            (true, true) => const Color(0xFF2C2C2E),
            (true, false) => Colors.white,
            (false, true) => scheme.surfaceContainerHighest,
            (false, false) => scheme.surface,
          },
          borderRadius: BorderRadius.circular(cupertino ? 999 : 18),
          border: Border.all(
            color: dark
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.black.withValues(alpha: 0.06),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.32 : 0.1),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: EdgeInsets.all(dense ? 0 : 6),
            child: GlassControls(child: child),
          ),
        ),
      ),
    );
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.hint,
    this.suffix,
    this.lines = 1,
    this.keyboard,
    this.capitalize = true,
    this.maxLength,
    this.onChanged,
    this.formatters = const [],
    this.enabled = true,
  });

  final TextEditingController controller;
  final String hint;
  final Widget? suffix;
  final int lines;
  final TextInputType? keyboard;
  final bool capitalize;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter> formatters;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    textInputAction: lines == 1 ? null : TextInputAction.newline,
    minLines: lines,
    maxLines: lines == 1 ? 1 : 8,
    keyboardType: keyboard,
    textCapitalization: capitalize
        ? TextCapitalization.sentences
        : TextCapitalization.none,
    autocorrect: capitalize,
    onChanged: onChanged,
    inputFormatters: [
      ...formatters,
      LengthLimitingTextInputFormatter(maxLength),
    ],
    style: TextStyle(
      fontSize: AppPlatform.isCupertino ? 16 : 14.5,
      fontWeight: AppPlatform.isCupertino ? FontWeight.w400 : FontWeight.w500,
      color: Theme.of(context).colorScheme.onSurface,
    ),
    decoration: appInputDecoration(context, hint, suffix: suffix),
  );
}

class AppSearchField extends StatefulWidget {
  const AppSearchField({
    super.key,
    this.controller,
    this.focusNode,
    required this.hint,
    required this.onChanged,
    this.onClose,
    this.onSubmitted,
    this.clearTooltip = 'Очистить',
    this.autofocus = false,
    this.dense = false,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClose;
  final ValueChanged<String>? onSubmitted;
  final String clearTooltip;
  final bool autofocus;
  final bool dense;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  TextEditingController? _own;

  TextEditingController get _controller =>
      widget.controller ?? (_own ??= TextEditingController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) => GlassControls.of(context)
      ? _field()
      : AppSearchSurface(dense: widget.dense, child: _field());

  Widget _field() => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => TextField(
      controller: _controller,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textInputAction: TextInputAction.search,
      autocorrect: false,
      style: TextStyle(
        fontSize: AppPlatform.isCupertino ? 16 : 14.5,
        fontWeight: AppPlatform.isCupertino ? FontWeight.w400 : FontWeight.w500,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      decoration:
          appInputDecoration(
            context,
            widget.hint,
            icon: Icons.search_rounded,
            suffix: widget.onClose == null && _controller.text.isEmpty
                ? null
                : IconButton(
                    onPressed: widget.onClose ?? _clear,
                    tooltip: widget.onClose == null
                        ? widget.clearTooltip
                        : 'Закрыть поиск',
                    icon: const AppIcon(Icons.close_rounded, size: 18),
                  ),
          ).copyWith(
            constraints: const BoxConstraints(minHeight: 44),
            contentPadding: EdgeInsets.symmetric(
              vertical: AppPlatform.isCupertino ? 10 : 11,
            ),
            filled: false,
            hintMaxLines: 1,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
    ),
  );
}

class AppLabeledField extends StatelessWidget {
  const AppLabeledField({
    super.key,
    required this.label,
    required this.child,
    this.required = false,
  });

  final String label;
  final Widget child;
  final bool required;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: label,
              children: [
                if (required)
                  TextSpan(
                    text: ' *',
                    style: TextStyle(color: scheme.error),
                  ),
              ],
            ),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class AppSectionTitle extends StatelessWidget {
  const AppSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 10),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}

class AppPickerField extends StatelessWidget {
  const AppPickerField({
    super.key,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.icon = Icons.expand_more_rounded,
    this.leading,
    this.onClear,
    this.height = 46,
    this.busy = false,
  });

  final String? value;
  final String placeholder;
  final VoidCallback? onTap;
  final IconData icon;
  final IconData? leading;
  final VoidCallback? onClear;
  final double height;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final empty = value == null;
    final clear = empty ? null : onClear;
    final cupertino = AppPlatform.isCupertino;
    return Opacity(
      opacity: onTap == null && !busy ? 0.5 : 1,
      child: Material(
        color: cupertino
            ? Theme.of(context).inputDecorationTheme.fillColor
            : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cupertino ? 14 : 12),
          side: cupertino
              ? BorderSide.none
              : BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy ? null : onTap,
          child: SizedBox(
            height: height,
            child: Row(
              children: [
                const SizedBox(width: 12),
                if (leading != null) ...[
                  AppIcon(leading, size: 19, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    value ?? placeholder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: empty ? scheme.onSurfaceVariant : scheme.onSurface,
                    ),
                  ),
                ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(left: 6, right: 12),
                    child: SizedBox.square(
                      dimension: 18,
                      child: AppSpinner(strokeWidth: 2),
                    ),
                  )
                else if (clear != null)
                  IconButton(
                    onPressed: clear,
                    tooltip: 'Очистить',
                    icon: const AppIcon(Icons.close_rounded, size: 18),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(left: 6, right: 12),
                    child: AppIcon(
                      icon,
                      size: 19,
                      color: scheme.onSurfaceVariant,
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

class AppTag extends StatelessWidget {
  const AppTag({
    super.key,
    required this.label,
    required this.color,
    this.dot = false,
    this.outlined = false,
    this.icon,
  });

  final String label;
  final Color color;
  final bool dot;
  final bool outlined;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = context.readableInk(color);
    return Container(
      constraints: const BoxConstraints(maxWidth: 300),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.26 : 0.11),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: outlined ? ink.withValues(alpha: 0.5) : Colors.transparent,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            AppIcon(icon, size: 13, color: ink),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AppHint extends StatelessWidget {
  const AppHint(this.text, {super.key, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 12.5,
      height: 1.4,
      fontWeight: FontWeight.w500,
      color: error
          ? Theme.of(context).colorScheme.error
          : Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class AppErrorBanner extends StatelessWidget {
  const AppErrorBanner(this.text, {super.key, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(
        color: scheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          AppIcon(Icons.error_outline_rounded, size: 19, color: scheme.error),
          const SizedBox(width: 10),
          Expanded(child: AppHint(text, error: true)),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Повторить')),
        ],
      ),
    );
  }
}

class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSheetIconTile(icon: icon, size: 52),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        if (text != null) ...[
          const SizedBox(height: 6),
          Text(
            text!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}

class AppDropButton extends StatelessWidget {
  const AppDropButton({
    super.key,
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.badge = 0,
  });

  final String label;
  final String tooltip;
  final VoidCallback? onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final glass = GlassControls.of(context);
    return Tooltip(
      message: tooltip,
      child: Badge(
        isLabelVisible: badge > 0,
        label: Text(badge > 99 ? '99+' : '$badge'),
        offset: const Offset(2, -4),
        child: Material(
          color: glass ? Colors.transparent : scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              AppPlatform.isCupertino ? 14 : 12,
            ),
            side: glass || AppPlatform.isCupertino
                ? BorderSide.none
                : BorderSide(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 44,
              constraints: const BoxConstraints(maxWidth: 148),
              padding: const EdgeInsets.only(left: 12, right: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  AppIcon(
                    Icons.arrow_drop_down_rounded,
                    size: 20,
                    color: scheme.onSurfaceVariant,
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

class AppToolButton extends StatelessWidget {
  const AppToolButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.badge = 0,
    this.busy = false,
    this.filled = false,
    this.muted = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final int badge;
  final bool busy;
  final bool filled;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final glass = GlassControls.of(context);
    final ink = filled
        ? scheme.onPrimary
        : scheme.onSurfaceVariant.withValues(alpha: muted ? 0.45 : 1);
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: onPressed == null ? 0.4 : 1,
        child: Material(
          color: filled
              ? scheme.primary
              : glass
              ? Colors.transparent
              : scheme.surface,
          shape: AppPlatform.isCupertino
              ? const CircleBorder()
              : RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: filled || glass
                      ? BorderSide.none
                      : BorderSide(color: scheme.outlineVariant),
                ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy ? null : onPressed,
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: busy
                    ? SizedBox.square(
                        dimension: 18,
                        child: AppSpinner(strokeWidth: 2, color: ink),
                      )
                    : Badge(
                        isLabelVisible: badge > 0,
                        label: Text('$badge'),
                        backgroundColor: scheme.primary,
                        textColor: scheme.onPrimary,
                        child: AppIcon(icon, size: 21, color: ink),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
