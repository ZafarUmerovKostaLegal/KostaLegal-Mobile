import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/timesheet_dates.dart';
import '../tt_global_timer_controller.dart';

class TtTimerPipFace extends StatelessWidget {
  const TtTimerPipFace({super.key});

  static const _bg = Color(0xFF12151C);
  static const _panel = Color(0xFF1A1F2B);
  static const _amber = Color(0xFFF59E0B);
  static const _red = Color(0xFFEF4444);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _bg,
      child: AbsorbPointer(
        child: Consumer<TtGlobalTimerController>(
          builder: (context, timer, _) {
            if (!timer.isActive) {
              return const Center(
                child: Text(
                  'Таймер остановлен',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              );
            }

            final title = timer.timer?.titleLine.trim() ?? 'Таймер';
            final subtitle = timer.timer?.subtitleLine.trim() ?? '';
            final paused = timer.isPaused;

            return LayoutBuilder(
              builder: (context, constraints) {
                final pad = (constraints.maxHeight < 140) ? 8.0 : 12.0;
                final elapsedSize = (constraints.maxHeight * 0.28).clamp(
                  22.0,
                  36.0,
                );

                return Padding(
                  padding: EdgeInsets.all(pad),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: _panel,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(pad),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: (constraints.maxWidth - pad * 2).clamp(
                              120.0,
                              420.0,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _LiveDot(paused: paused),
                                  const SizedBox(width: 6),
                                  Text(
                                    paused ? 'Пауза' : 'Учёт времени',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.5,
                                      ),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                TimesheetDates.formatHms(timer.elapsedSeconds),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: elapsedSize,
                                  height: 1,
                                  letterSpacing: 0.6,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                title,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              if (subtitle.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.45),
                                    fontWeight: FontWeight.w500,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _LiveDot extends StatefulWidget {
  const _LiveDot({required this.paused});

  final bool paused;

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _opacity = Tween(begin: 0.35, end: 1.0).animate(_controller);
    if (!widget.paused) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _LiveDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paused) {
      _controller.stop();
      _controller.value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: widget.paused ? const AlwaysStoppedAnimation(0.45) : _opacity,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: widget.paused ? TtTimerPipFace._amber : TtTimerPipFace._red,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
