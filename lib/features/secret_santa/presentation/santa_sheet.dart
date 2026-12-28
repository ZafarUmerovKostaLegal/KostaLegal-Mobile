import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/platform/app_platform.dart';
import '../../../core/widgets/adaptive_controls.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_sheet.dart';
import '../domain/santa_models.dart';
import 'santa_admin_view.dart';
import 'santa_cubits.dart';

const _red = Color(0xFFB3263A);
const _pine = Color(0xFF1F5A3C);

String santaDate(DateTime date) => DateFormat('d MMMM', 'ru').format(date);

Future<void> showSecretSanta(
  BuildContext context,
  SantaRepository repository,
) => showAppSheet<void>(
  context: context,
  expand: true,
  useRootNavigator: true,
  builder: (_) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => SantaCubit(repository)..load()),
      BlocProvider(
        create: (context) => SantaAdminCubit(
          repository,
          onChanged: () => context.read<SantaCubit>().load(),
        ),
      ),
    ],
    child: const SantaSheet(),
  ),
);

class SantaSheet extends StatefulWidget {
  const SantaSheet({super.key});

  @override
  State<SantaSheet> createState() => _SantaSheetState();
}

class _SantaSheetState extends State<SantaSheet> {
  bool _settings = false;

  void _select(Set<bool> value) {
    setState(() => _settings = value.first);
    final admin = context.read<SantaAdminCubit>();
    if (_settings && admin.state.admin == null) unawaited(admin.load());
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<SantaCubit, SantaState>(
    builder: (context, state) {
      final mine = state.mine;
      final title = mine?.game?.title ?? '';
      return AppSheetLayout(
        scrollable: false,
        bodyPadding: EdgeInsets.zero,
        header: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSheetHeader(
              leading: const Text('🎅', style: TextStyle(fontSize: 30)),
              title: title.isEmpty ? 'Тайный Санта' : title,
              onClose: () => Navigator.of(context).pop(),
            ),
            if (mine?.isAdmin ?? false) ...[
              const SizedBox(height: 12),
              AppSegmentedControl<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Игра')),
                  ButtonSegment(value: true, label: Text('Настройки')),
                ],
                selected: {_settings},
                onSelectionChanged: _select,
              ),
            ],
          ],
        ),
        body: _settings ? const SantaAdminView() : _game(context, state),
      );
    },
  );

  Widget _game(BuildContext context, SantaState state) {
    final mine = state.mine;
    final error = state.error;
    if (mine == null && error == null) {
      return const Center(child: AppSpinner());
    }
    final game = mine?.game;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (error != null)
          AppErrorBanner(error, onRetry: context.read<SantaCubit>().load),
        if (mine != null && game == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: AppHint('Игра ещё не создана.'),
          ),
        if (mine != null && game != null) ...[
          SantaGifteeCard(
            key: ValueKey((game, mine.receiver)),
            mine: mine,
            hidden: state.hidden,
            onHidden: context.read<SantaCubit>().setHidden,
            reveal: context.read<SantaCubit>().reveal,
          ),
          const SizedBox(height: 12),
          _CountdownCard(game: game),
          const SizedBox(height: 12),
          _RoomCard(game: game, count: mine.count),
        ],
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.gradient});

  final Widget child;
  final List<Color>? gradient;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: gradient == null ? scheme.surfaceContainerHighest : null,
        gradient: gradient == null
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradient!,
              ),
        borderRadius: BorderRadius.circular(AppPlatform.isCupertino ? 22 : 16),
      ),
      child: child,
    );
  }
}

class SantaGifteeCard extends StatefulWidget {
  const SantaGifteeCard({
    super.key,
    required this.mine,
    required this.hidden,
    required this.onHidden,
    required this.reveal,
    this.random,
  });

  final SantaMine mine;
  final bool hidden;
  final ValueChanged<bool> onHidden;
  final Future<String> Function() reveal;
  final Random? random;

  @override
  State<SantaGifteeCard> createState() => _SantaGifteeCardState();
}

class _SantaGifteeCardState extends State<SantaGifteeCard> {
  late final _random = widget.random ?? Random();
  late String? _receiver = widget.mine.receiver;
  String _decoy = '';
  String? _error;
  bool _spinning = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _shuffle(List<Duration> steps) {
    final done = Completer<void>();
    var i = 0;
    void next() {
      setState(() => _decoy = santaDecoyName(_random));
      if (i == steps.length) return done.complete();
      _timer = Timer(steps[i++], next);
    }

    next();
    return done.future;
  }

  Future<void> _reveal() async {
    final steps = santaShuffleSteps(
      calm: MediaQuery.disableAnimationsOf(context),
    );
    setState(() {
      _spinning = true;
      _error = null;
    });
    final shuffle = _shuffle(steps);
    try {
      final name = await widget.reveal();
      await shuffle;
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
      widget.onHidden(false);
      setState(() {
        _receiver = name;
        _spinning = false;
      });
    } catch (error) {
      _timer?.cancel();
      if (!mounted) return;
      setState(() {
        _spinning = false;
        _error = userErrorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.mine.game!;
    final receiver = _receiver;
    final shown = receiver != null && !_spinning;
    final playing = widget.mine.participant && game.drawn;
    return _Card(
      gradient: const [_red, Color(0xFF7A1424)],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Ваш подопечный',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              if (playing && shown)
                Semantics(
                  container: true,
                  label: 'Показывать имя',
                  toggled: !widget.hidden,
                  button: true,
                  excludeSemantics: true,
                  child: IconButton(
                    onPressed: () => widget.onHidden(!widget.hidden),
                    icon: AppIcon(
                      widget.hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (!widget.mine.participant)
            _note('Вы не участвуете в этой игре.')
          else if (!game.drawn)
            _note('🔒  Жеребьёвка ещё не проведена — загляните позже.')
          else ...[
            _person(shown ? receiver : _decoy, shown),
            if (shown) ...[
              if (game.budget.isNotEmpty || game.exchangeOn != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (game.budget.isNotEmpty)
                        _tag('💰 Бюджет: ${game.budget}'),
                      if (game.exchangeOn case final date?)
                        _tag('📅 Обмен подарками ${santaDate(date)}'),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              _note(
                'Это видите только вы. Кто кому выпал, не знает никто, даже '
                'администратор.',
              ),
            ] else ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _spinning ? null : _reveal,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _red,
                  disabledBackgroundColor: Colors.white54,
                  disabledForegroundColor: _red,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  _spinning ? '🎁  Выбираем…' : '🎁  Узнать подопечного',
                ),
              ),
            ],
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _note(error),
              ),
          ],
        ],
      ),
    );
  }

  Widget _note(String text) => Text(
    text,
    style: const TextStyle(fontSize: 13.5, height: 1.4, color: Colors.white),
  );

  Widget _tag(String text) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12.5, color: Colors.white),
      ),
    ),
  );

  Widget _person(String name, bool shown) {
    final idle = !shown && !_spinning;
    final veiled = _spinning || shown && widget.hidden;
    final label = idle
        ? '— — —'
        : (shown && widget.hidden ? '•••• ••••••' : name);
    return Row(
      children: [
        CircleAvatar(
          radius: 26,
          backgroundColor: Colors.white,
          child: Text(
            idle || shown && widget.hidden ? '?' : santaInitials(name),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _red,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                excluding: !shown || widget.hidden,
                child: Opacity(
                  opacity: veiled ? 0.6 : 1,
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _spinning
                    ? 'Выбираем…'
                    : !shown
                    ? 'Нажмите кнопку — имя появится через несколько секунд'
                    : widget.hidden
                    ? 'Имя скрыто — нажмите на глаз, чтобы увидеть'
                    : 'Подарок — сюрприз, держите в секрете',
                style: const TextStyle(fontSize: 12.5, color: Colors.white70),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CountdownCard extends StatefulWidget {
  const _CountdownCard({required this.game});

  final SantaGame game;

  @override
  State<_CountdownCard> createState() => _CountdownCardState();
}

class _CountdownCardState extends State<_CountdownCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.game.exchangeOn != null) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _cell(int value, String unit) => Expanded(
    child: Column(
      children: [
        Text(
          value.toString().padLeft(2, '0'),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        Text(unit, style: const TextStyle(fontSize: 12, color: Colors.white70)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final date = widget.game.exchangeOn;
    final left = date == null ? null : santaTimeLeft(date, DateTime.now());
    const headline = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      color: Colors.white,
    );
    return _Card(
      gradient: const [_pine, Color(0xFF123D27)],
      child: left == null
          ? Center(
              child: Text(
                date == null ? 'Тайный Санта' : 'Обмен подарками сегодня!',
                textAlign: TextAlign.center,
                style: headline,
              ),
            )
          : Column(
              children: [
                const Text(
                  'До обмена подарками',
                  style: TextStyle(fontSize: 13, color: Colors.white70),
                ),
                const SizedBox(height: 2),
                Text(
                  '${left.days} ${santaDaysWord(left.days)}',
                  style: headline,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _cell(left.days, 'дн'),
                    _cell(left.hours, 'ч'),
                    _cell(left.minutes, 'мин'),
                    _cell(left.seconds, 'сек'),
                  ],
                ),
              ],
            ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.game, required this.count});

  final SantaGame game;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Комната',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          fact('Участников', '$count'),
          if (game.budget.isNotEmpty) fact('Бюджет', game.budget),
          if (game.exchangeOn case final date?)
            fact('Дата обмена', santaDate(date)),
          const AppHint('Кто кому дарит, не видит никто'),
        ],
      ),
    );
  }
}
