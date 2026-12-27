import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../model/info_content.dart';
import 'info_mail_link.dart';

class InfoHero extends StatelessWidget {
  const InfoHero({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.surface,
            Color.lerp(scheme.primary, scheme.surface, 0.92)!,
          ],
        ),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: AppIcon(icon, color: scheme.primary, size: 22),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.45,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class InfoContentCardTile extends StatefulWidget {
  const InfoContentCardTile({
    super.key,
    required this.card,
    required this.index,
    this.questionLabel,
    this.answerLabel,
  });

  final InfoContentCard card;
  final int index;
  final String? questionLabel;
  final String? answerLabel;

  @override
  State<InfoContentCardTile> createState() => _InfoContentCardTileState();
}

class _InfoContentCardTileState extends State<InfoContentCardTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<Offset> _slide;
  Timer? _start;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(_ctrl);
    _start = Timer(Duration(milliseconds: 40 * widget.index), _ctrl.forward);
  }

  @override
  void dispose() {
    _start?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tones = infoToneColors(
      widget.card.tone,
      Theme.of(context).brightness,
    );
    final showQa = widget.questionLabel != null && widget.answerLabel != null;

    return FadeTransition(
      opacity: _ctrl,
      child: SlideTransition(
        position: _slide,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tones.bg,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: tones.border),
                ),
                child: AppIcon(widget.card.icon, size: 20, color: tones.fg),
              ),
              const SizedBox(height: 12),
              if (showQa) ...[
                Text(
                  widget.questionLabel!,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                widget.card.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  letterSpacing: -0.2,
                ),
              ),
              if (widget.card.body.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                if (showQa) ...[
                  Text(
                    widget.answerLabel!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  widget.card.body,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (widget.card.mailto case final email?) ...[
                const SizedBox(height: 12),
                InfoMailLink(email: email, color: tones.fg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
