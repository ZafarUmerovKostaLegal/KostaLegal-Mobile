import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../auth/domain/entities/user.dart';

class HomeHubGreeting extends StatefulWidget {
  const HomeHubGreeting({
    super.key,
    required this.user,
    this.loading = false,
    this.now,
  });

  final User? user;
  final bool loading;
  final DateTime? now;

  @override
  State<HomeHubGreeting> createState() => _HomeHubGreetingState();
}

class _HomeHubGreetingState extends State<HomeHubGreeting> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _syncClock();
  }

  @override
  void didUpdateWidget(covariant HomeHubGreeting oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.now != widget.now) {
      _syncClock();
    }
  }

  void _syncClock() {
    _timer?.cancel();
    _timer = null;
    if (widget.now != null) {
      _now = widget.now!;
      return;
    }
    _now = DateTime.now();
    _scheduleTick();
  }

  void _scheduleTick() {
    final nextMinute = DateTime(
      _now.year,
      _now.month,
      _now.day,
      _now.hour,
      _now.minute,
    ).add(const Duration(minutes: 1));
    final delay =
        nextMinute.difference(DateTime.now()) +
        const Duration(milliseconds: 50);
    _timer?.cancel();
    _timer = Timer(delay, () {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      _scheduleTick();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static String _greetingKey(int hour) {
    if (hour >= 5 && hour < 12) return 'morning';
    if (hour >= 12 && hour < 18) return 'afternoon';
    return 'evening';
  }

  static String _firstName(User? user, String fallback) {
    final display = user?.displayName.trim() ?? '';
    if (display.isNotEmpty) {
      return display.split(RegExp(r'\s+')).first;
    }
    final email = user?.email.trim() ?? '';
    if (email.isNotEmpty) {
      return email.split('@').first;
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = AppStrings.of(context);
    final locale = Localizations.localeOf(context).toString();
    final title = widget.loading
        ? s.loading
        : s.greeting(
            _greetingKey(_now.hour),
            _firstName(widget.user, s.userFallback),
          );
    final time = DateFormat.Hm(locale).format(_now);
    final weekday = DateFormat.EEEE(locale).format(_now);
    final date = DateFormat.MMMMd(locale).format(_now);
    final meta = '$weekday, $date · $time'.toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          meta,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 1.2,
            letterSpacing: 0.65,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.5,
            height: 1.18,
            color: scheme.onSurface,
          ),
        ),
      ],
    );
  }
}
