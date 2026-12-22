import 'package:flutter/material.dart';

const double kAppSheetMaxWidth = 640;

Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool expand = false,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    elevation: 0,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    constraints: const BoxConstraints(maxWidth: kAppSheetMaxWidth),
    builder: (ctx) => AppSheetFrame(expand: expand, child: builder(ctx)),
  );
}

class AppSheetFrame extends StatelessWidget {
  const AppSheetFrame({super.key, required this.child, this.expand = false});

  final Widget child;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxHeight = constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : media.size.height * 0.9;
              return ConstrainedBox(
                constraints: expand
                    ? BoxConstraints.tightFor(height: maxHeight)
                    : BoxConstraints(maxHeight: maxHeight),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: scheme.outlineVariant),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(17),
                    child: Material(
                      type: MaterialType.transparency,
                      child: child,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class AppSheetLayout extends StatelessWidget {
  const AppSheetLayout({
    super.key,
    this.header,
    required this.body,
    this.footer,
    this.scrollable = true,
    this.bodyPadding = const EdgeInsets.fromLTRB(14, 8, 14, 8),
  });

  final Widget? header;
  final Widget body;
  final Widget? footer;
  final bool scrollable;
  final EdgeInsetsGeometry bodyPadding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final divider = Divider(
      height: 1,
      thickness: 1,
      color: scheme.outlineVariant.withValues(alpha: 0.7),
    );
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              child: header,
            ),
            divider,
          ],
          Flexible(
            fit: constraints.hasTightHeight ? FlexFit.tight : FlexFit.loose,
            child: scrollable
                ? SingleChildScrollView(padding: bodyPadding, child: body)
                : Padding(padding: bodyPadding, child: body),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: footer,
            ),
        ],
      ),
    );
  }
}

class AppSheetIconTile extends StatelessWidget {
  const AppSheetIconTile({
    super.key,
    required this.icon,
    this.color,
    this.size = 36,
  });

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      child: Icon(icon, size: size / 2, color: accent),
    );
  }
}

class AppSheetHeader extends StatelessWidget {
  const AppSheetHeader({
    super.key,
    required this.title,
    this.icon,
    this.iconColor,
    this.caption,
    this.subtitle,
    this.trailing,
    this.onClose,
    this.leading,
  });

  final Widget? leading;
  final String title;
  final IconData? icon;
  final Color? iconColor;
  final String? caption;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final caption = this.caption?.trim();
    final subtitle = this.subtitle?.trim();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leading != null) ...[
          leading!,
          const SizedBox(width: 12),
        ] else if (icon != null) ...[
          AppSheetIconTile(icon: icon!, color: iconColor),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (caption != null && caption.isNotEmpty) ...[
                Text(
                  caption.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 3),
              ],
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: scheme.onSurface,
                ),
              ),
              if (subtitle != null && subtitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          Flexible(
            flex: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: trailing!,
            ),
          ),
        ],
        if (onClose != null) ...[
          const SizedBox(width: 4),
          SizedBox(
            width: 34,
            height: 34,
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: 'Закрыть',
              onPressed: onClose,
              icon: Icon(
                Icons.close_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class AppSheetAction extends StatelessWidget {
  const AppSheetAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.hint,
    this.enabled = true,
    this.danger = false,
    this.emphasize = false,
    this.selected = false,
    this.leading,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String? hint;
  final VoidCallback onTap;
  final bool enabled;
  final bool danger;
  final bool emphasize;
  final bool selected;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.38);
    final strong = emphasize || selected;
    final accent = !enabled
        ? muted
        : danger
        ? scheme.error
        : strong
        ? scheme.primary
        : scheme.onSurface;
    final iconBg = !enabled
        ? scheme.onSurface.withValues(alpha: 0.04)
        : danger
        ? scheme.error.withValues(alpha: 0.08)
        : strong
        ? scheme.primary.withValues(alpha: 0.08)
        : scheme.surfaceContainerLowest;
    final iconBorder = !enabled
        ? scheme.outlineVariant.withValues(alpha: 0.6)
        : danger
        ? scheme.error.withValues(alpha: 0.25)
        : strong
        ? scheme.primary.withValues(alpha: 0.2)
        : scheme.outlineVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: 0.05)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              children: [
                leading ??
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: iconBorder),
                      ),
                      child: Icon(icon, size: 18, color: accent),
                    ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          letterSpacing: -0.1,
                          color: accent,
                        ),
                      ),
                      if (hint != null && hint!.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(
                          hint!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: enabled
                                ? scheme.onSurfaceVariant
                                : scheme.onSurfaceVariant.withValues(
                                    alpha: 0.55,
                                  ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                trailing ??
                    Icon(
                      selected
                          ? Icons.check_rounded
                          : Icons.chevron_right_rounded,
                      size: 20,
                      color: selected
                          ? scheme.primary
                          : scheme.outlineVariant.withValues(
                              alpha: enabled ? 1 : 0.5,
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

class AppSheetDivider extends StatelessWidget {
  const AppSheetDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Divider(
        height: 1,
        color: Theme.of(
          context,
        ).colorScheme.outlineVariant.withValues(alpha: 0.7),
      ),
    );
  }
}

class AppSheetCancelButton extends StatelessWidget {
  const AppSheetCancelButton({
    super.key,
    this.label = 'Отмена',
    this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 42,
      child: OutlinedButton(
        onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurfaceVariant,
          side: BorderSide(color: scheme.outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        child: Text(label),
      ),
    );
  }
}

class AppSheetFooterButtons extends StatelessWidget {
  const AppSheetFooterButtons({
    super.key,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel = 'Отмена',
    this.onSecondary,
    this.busy = false,
    this.danger = false,
    this.primaryFlex = 1,
  });

  final int primaryFlex;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final bool busy;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Row(
      children: [
        Expanded(
          child: AppSheetCancelButton(
            label: secondaryLabel,
            onPressed: busy
                ? null
                : (onSecondary ?? () => Navigator.of(context).maybePop()),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: primaryFlex,
          child: SizedBox(
            height: 42,
            child: FilledButton(
              onPressed: busy ? null : onPrimary,
              style: FilledButton.styleFrom(
                shape: shape,
                backgroundColor: danger ? scheme.error : null,
                foregroundColor: danger ? scheme.onError : null,
                textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      primaryLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class AppSheetActionItem<T> {
  const AppSheetActionItem({
    required this.value,
    required this.icon,
    required this.label,
    this.hint,
    this.enabled = true,
    this.danger = false,
    this.emphasize = false,
    this.selected = false,
    this.separated = false,
  });

  final T value;
  final IconData icon;
  final String label;
  final String? hint;
  final bool enabled;
  final bool danger;
  final bool emphasize;
  final bool selected;
  final bool separated;
}

Future<T?> showAppActionSheet<T>({
  required BuildContext context,
  required String title,
  required List<AppSheetActionItem<T>> actions,
  IconData icon = Icons.more_horiz_rounded,
  Color? iconColor,
  String caption = 'Действия',
  String? subtitle,
  Widget? trailing,
  Widget? top,
  bool useRootNavigator = false,
}) {
  return showAppSheet<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    builder: (ctx) => AppSheetLayout(
      header: AppSheetHeader(
        icon: icon,
        iconColor: iconColor,
        caption: caption,
        title: title,
        subtitle: subtitle,
        trailing: trailing,
      ),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?top,
          for (final a in actions) ...[
            if (a.separated) const AppSheetDivider(),
            AppSheetAction(
              icon: a.icon,
              label: a.label,
              hint: a.hint,
              enabled: a.enabled,
              danger: a.danger,
              emphasize: a.emphasize,
              selected: a.selected,
              onTap: () => Navigator.pop(ctx, a.value),
            ),
          ],
        ],
      ),
      footer: const AppSheetCancelButton(),
    ),
  );
}

class AppSheetEditorFooter extends StatelessWidget {
  const AppSheetEditorFooter({
    super.key,
    required this.canSave,
    required this.busy,
    required this.onSave,
    this.onDelete,
    this.saveLabel = 'Сохранить',
  });

  final bool canSave;
  final bool busy;
  final VoidCallback onSave;
  final VoidCallback? onDelete;
  final String saveLabel;

  @override
  Widget build(BuildContext context) {
    if (!canSave) return const AppSheetCancelButton(label: 'Закрыть');
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        if (onDelete != null) ...[
          SizedBox(
            width: 42,
            height: 42,
            child: OutlinedButton(
              onPressed: busy ? null : onDelete,
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                foregroundColor: scheme.error,
                backgroundColor: scheme.error.withValues(alpha: 0.06),
                side: BorderSide(color: scheme.error.withValues(alpha: 0.3)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Icon(Icons.delete_outline_rounded, size: 20),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: AppSheetFooterButtons(
            primaryLabel: saveLabel,
            onPrimary: onSave,
            busy: busy,
          ),
        ),
      ],
    );
  }
}

Future<bool> showAppConfirmSheet({
  required BuildContext context,
  required String title,
  required String confirmLabel,
  String? message,
  String caption = 'Подтверждение',
  IconData icon = Icons.help_outline_rounded,
  Color? iconColor,
  String cancelLabel = 'Отмена',
  bool danger = false,
  bool useRootNavigator = false,
}) async {
  final ok = await showAppSheet<bool>(
    context: context,
    useRootNavigator: useRootNavigator,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return AppSheetLayout(
        header: AppSheetHeader(
          icon: icon,
          iconColor: iconColor ?? (danger ? scheme.error : null),
          caption: caption,
          title: title,
          onClose: () => Navigator.of(ctx).pop(false),
        ),
        bodyPadding: message == null
            ? const EdgeInsets.only(top: 4)
            : const EdgeInsets.fromLTRB(16, 14, 16, 10),
        body: message == null
            ? const SizedBox.shrink()
            : Text(
                message,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurfaceVariant,
                ),
              ),
        footer: AppSheetFooterButtons(
          primaryLabel: confirmLabel,
          secondaryLabel: cancelLabel,
          danger: danger,
          onPrimary: () => Navigator.of(ctx).pop(true),
          onSecondary: () => Navigator.of(ctx).pop(false),
        ),
      );
    },
  );
  return ok == true;
}

Future<String?> showAppTextPromptSheet({
  required BuildContext context,
  required String title,
  required String confirmLabel,
  String? message,
  String caption = 'Подтверждение',
  IconData icon = Icons.edit_note_rounded,
  String hint = 'Комментарий',
  String cancelLabel = 'Отмена',
  bool danger = false,
  bool required = false,
  String initialValue = '',
  int minLines = 3,
  int maxLines = 5,
  int? maxLength,
  bool useRootNavigator = false,
}) {
  return showAppSheet<String>(
    context: context,
    useRootNavigator: useRootNavigator,
    builder: (_) => _AppTextPrompt(
      title: title,
      confirmLabel: confirmLabel,
      message: message,
      caption: caption,
      icon: icon,
      hint: hint,
      cancelLabel: cancelLabel,
      danger: danger,
      required: required,
      initialValue: initialValue,
      minLines: minLines,
      maxLines: maxLines,
      maxLength: maxLength,
    ),
  );
}

class _AppTextPrompt extends StatefulWidget {
  const _AppTextPrompt({
    required this.title,
    required this.confirmLabel,
    required this.message,
    required this.caption,
    required this.icon,
    required this.hint,
    required this.cancelLabel,
    required this.danger,
    required this.required,
    required this.initialValue,
    required this.minLines,
    required this.maxLines,
    required this.maxLength,
  });

  final String title;
  final String confirmLabel;
  final String? message;
  final String caption;
  final IconData icon;
  final String hint;
  final String cancelLabel;
  final bool danger;
  final bool required;
  final String initialValue;
  final int minLines;
  final int maxLines;
  final int? maxLength;

  @override
  State<_AppTextPrompt> createState() => _AppTextPromptState();
}

class _AppTextPromptState extends State<_AppTextPrompt> {
  late final _controller = TextEditingController(text: widget.initialValue);

  void _submit() {
    final text = _controller.text.trim();
    if (widget.required && text.isEmpty) return;
    Navigator.of(context).pop(text);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = _controller.text.trim();
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: widget.icon,
        iconColor: widget.danger ? scheme.error : null,
        caption: widget.caption,
        title: widget.title,
        onClose: () => Navigator.of(context).maybePop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.message != null) ...[
            Text(
              widget.message!,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: widget.minLines,
            maxLines: widget.maxLines,
            maxLength: widget.maxLength,
            onSubmitted: widget.maxLines == 1 ? (_) => _submit() : null,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: widget.hint,
              filled: true,
              fillColor: scheme.surface,
              isDense: true,
              counterText: '',
              contentPadding: const EdgeInsets.all(14),
              border: border,
              enabledBorder: border,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: scheme.primary, width: 1.4),
              ),
              hintStyle: TextStyle(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: widget.confirmLabel,
        secondaryLabel: widget.cancelLabel,
        danger: widget.danger,
        onPrimary: widget.required && text.isEmpty ? null : _submit,
      ),
    );
  }
}
