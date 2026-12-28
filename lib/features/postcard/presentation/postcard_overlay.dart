import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../domain/firm_postcard.dart';
import 'postcard_cubit.dart';

class PostcardHost extends StatefulWidget {
  const PostcardHost({super.key, required this.cubit});

  final PostcardCubit cubit;

  @override
  State<PostcardHost> createState() => _PostcardHostState();
}

class _PostcardHostState extends State<PostcardHost>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.cubit.check();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<PostcardCubit, FirmPostcard?>(
        bloc: widget.cubit,
        builder: (context, card) => card == null
            ? const SizedBox.shrink()
            : PostcardOverlay(card: card, onClose: widget.cubit.dismiss),
      );
}

const _gold = Color(0xFFE2B866);
const _paper = Color(0xFFFFFBF2);
const _ink = Color(0xFF3B2A20);
const _wine = Color(0xFF7A1F2E);

class PostcardOverlay extends StatefulWidget {
  const PostcardOverlay({super.key, required this.card, required this.onClose});

  final FirmPostcard card;
  final VoidCallback onClose;

  @override
  State<PostcardOverlay> createState() => _PostcardOverlayState();
}

class _PostcardOverlayState extends State<PostcardOverlay>
    with SingleTickerProviderStateMixin {
  static const _total = 4200;

  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _total),
  )..addListener(_onTick);
  bool _opened = false;
  bool _celebrated = false;

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _onTick() {
    if (_celebrated || _clock.value * _total < 980) return;
    _celebrated = true;
    unawaited(HapticFeedback.heavyImpact());
  }

  void _open() {
    if (_opened) return;
    setState(() => _opened = true);
    unawaited(HapticFeedback.mediumImpact());
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 1;
    } else {
      _clock.forward();
    }
  }

  void _replay() {
    _clock.reset();
    setState(() {
      _opened = false;
      _celebrated = false;
    });
  }

  double _phase(double from, double to, [Curve curve = Curves.easeInOut]) =>
      curve.transform(
        ((_clock.value * _total - from) / (to - from)).clamp(0.0, 1.0),
      );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Material(
      color: const Color(0xFF1B0D12),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            radius: 1.1,
            colors: [Color(0xFF5A1D2B), Color(0xFF1B0D12)],
          ),
        ),
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) {
            final cardIn = _phase(700, 1300, Curves.easeOutCubic);
            final cover = _phase(1580, 2480);
            final ready = _phase(2300, 2700);
            return Stack(
              fit: StackFit.expand,
              children: [
                SafeArea(
                  child: Center(
                    child: SizedBox(
                      width: 420,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                        child: Column(
                          children: [
                            const SizedBox(height: 12),
                            const Text(
                              'День рождения фирмы',
                              style: TextStyle(
                                fontSize: 15,
                                letterSpacing: 0.4,
                                fontWeight: FontWeight.w600,
                                color: _gold,
                              ),
                            ),
                            Expanded(
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (cardIn < 1)
                                    Opacity(
                                      opacity: 1 - cardIn,
                                      child: _Envelope(
                                        flap: _phase(280, 900),
                                        crack: _phase(0, 280),
                                        onOpen: _open,
                                      ),
                                    ),
                                  if (cardIn > 0)
                                    Opacity(
                                      opacity: cardIn,
                                      child: Transform.scale(
                                        scale: 0.8 + 0.2 * cardIn,
                                        child: _Card(
                                          card: widget.card,
                                          cover: cover,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(
                              height: 56,
                              child: ready == 0
                                  ? null
                                  : Opacity(
                                      opacity: ready,
                                      child: _Actions(
                                        onReplay: _replay,
                                        onClose: widget.onClose,
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_opened && _clock.isAnimating)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _PartyPainter(_clock.value * _total),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _Actions extends StatelessWidget {
  const _Actions({required this.onReplay, required this.onClose});

  final VoidCallback onReplay;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      children: [
        TextButton(
          onPressed: onReplay,
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          child: const Text('Открыть заново'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: onClose,
          style: FilledButton.styleFrom(
            backgroundColor: _gold,
            foregroundColor: _ink,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
          ),
          child: const Text('Спасибо'),
        ),
      ],
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/logo.svg',
    height: height,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

class _Envelope extends StatelessWidget {
  const _Envelope({
    required this.flap,
    required this.crack,
    required this.onOpen,
  });

  final double flap;
  final double crack;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      AspectRatio(
        aspectRatio: 1.45,
        child: LayoutBuilder(
          builder: (context, box) {
            final flapHeight = box.maxHeight * 0.56;
            final body = Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF3E6CF),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black45,
                    blurRadius: 30,
                    offset: Offset(0, 14),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              alignment: Alignment.bottomLeft,
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Для команды',
                          style: TextStyle(fontSize: 13, color: _ink),
                        ),
                        Text(
                          'партнёров и коллег',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _Logo(height: 34, color: _wine),
                ],
              ),
            );
            final lid = Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: flapHeight,
              child: Transform(
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateX(-pi * 0.95 * flap),
                child: const CustomPaint(painter: _FlapPainter()),
              ),
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (flap > 0.5) lid,
                Positioned.fill(child: body),
                if (flap <= 0.5) lid,
                Positioned(
                  top: flapHeight - 34,
                  left: box.maxWidth / 2 - 34,
                  child: Opacity(
                    opacity: 1 - flap,
                    child: Transform.scale(
                      scale: 1 - 0.18 * crack,
                      child: Semantics(
                        button: true,
                        label: 'Открыть открытку',
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: onOpen,
                          child: Container(
                            width: 68,
                            height: 68,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                center: Alignment(-0.35, -0.4),
                                colors: [Color(0xFFC0344A), _wine],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black38,
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const _Logo(height: 36, color: _gold),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      const SizedBox(height: 24),
      Opacity(
        opacity: 1 - crack,
        child: const Text(
          'Нажмите на печать, чтобы открыть поздравление',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, color: Colors.white70),
        ),
      ),
    ],
  );
}

class _FlapPainter extends CustomPainter {
  const _FlapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 4)
      ..quadraticBezierTo(0, 0, 8, 0)
      ..lineTo(size.width - 8, 0)
      ..quadraticBezierTo(size.width, 0, size.width, 4)
      ..lineTo(size.width / 2 + 10, size.height - 5)
      ..quadraticBezierTo(
        size.width / 2,
        size.height + 4,
        size.width / 2 - 10,
        size.height - 5,
      )
      ..close();
    canvas
      ..drawPath(path, Paint()..color = const Color(0xFFE8D6B6))
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0x66A8875A),
      );
  }

  @override
  bool shouldRepaint(_FlapPainter old) => false;
}

class _Card extends StatelessWidget {
  const _Card({required this.card, required this.cover});

  final FirmPostcard card;
  final double cover;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxHeight: 600),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(excluding: cover < 1, child: _inside()),
        if (cover < 1)
          Transform(
            alignment: Alignment.centerLeft,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0009)
              ..rotateY(pi / 2 * cover),
            child: _front(),
          ),
      ],
    ),
  );

  Widget _inside() => Container(
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _gold.withValues(alpha: 0.7), width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            card.insideEyebrow,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _wine,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            card.insideTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 21,
              height: 1.25,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16, horizontal: 60),
            child: Divider(height: 1, color: _gold),
          ),
          for (final paragraph in card.paragraphs)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                paragraph,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.5,
                  color: _ink,
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _front() => Container(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF9A2A3D), Color(0xFF5C1421)],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _gold, width: 1.5),
    ),
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _Logo(height: 54, color: _gold),
        const SizedBox(height: 18),
        const Text(
          'Kosta Legal',
          style: TextStyle(fontSize: 15, color: Color(0xFFF3E6CF)),
        ),
        const SizedBox(height: 6),
        Text(
          card.coverTitle,
          style: const TextStyle(
            fontSize: 44,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 14),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: _gold),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            child: Text(
              card.coverBadge,
              style: const TextStyle(fontSize: 13, color: _gold),
            ),
          ),
        ),
      ],
    ),
  );
}

class _PartyPainter extends CustomPainter {
  const _PartyPainter(this.time);

  final double time;

  static const _colors = [
    _gold,
    Color(0xFFE2475A),
    Color(0xFF7CC4F2),
    Color(0xFF7FD1A0),
    Color(0xFFFFF1C9),
    Color(0xFFC79BE8),
  ];
  static const _bursts = [
    Offset(0.18, 0.22),
    Offset(0.78, 0.18),
    Offset(0.5, 0.12),
    Offset(0.28, 0.48),
    Offset(0.72, 0.42),
    Offset(0.5, 0.58),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 42; i++) {
      final life = (time - 980 - (i % 12) * 50) / (2400 + (i % 5) * 250);
      if (life <= 0 || life >= 1) continue;
      canvas
        ..save()
        ..translate(
          size.width * (0.04 + (i * 0.0235) % 0.92) + 14 * sin(life * 9 + i),
          life * (size.height + 40) - 20,
        )
        ..rotate(life * 8 + i)
        ..drawRect(
          const Rect.fromLTWH(-4, -2.5, 8, 5),
          Paint()
            ..color = _colors[i % 6].withValues(alpha: min(1, (1 - life) * 3)),
        )
        ..restore();
    }
    for (var b = 0; b < _bursts.length; b++) {
      final life = (time - 1580 - b * 180) / 1100;
      if (life <= 0 || life >= 1) continue;
      final center = Offset(
        _bursts[b].dx * size.width,
        _bursts[b].dy * size.height,
      );
      final spread = Curves.easeOutCubic.transform(life);
      for (var s = 0; s < 12; s++) {
        final angle = s * pi / 6;
        final reach = (58 + (s % 4) * 14) * spread;
        canvas.drawCircle(
          center + Offset(cos(angle), sin(angle)) * reach,
          3 * (1 - life) + 0.6,
          Paint()..color = _colors[(b + s) % 5].withValues(alpha: 1 - life),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PartyPainter old) => old.time != time;
}
