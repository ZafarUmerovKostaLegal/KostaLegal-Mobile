import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

void installErrorHandlers() {
  PlatformDispatcher.instance.onError = (error, stack) {
    reportAppError(error, stack);
    return true;
  };
  if (!kDebugMode) ErrorWidget.builder = (_) => const BrokenWidgetNotice();
}

void reportAppError(Object error, StackTrace stack, [String? step]) {
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'kosta legal',
      context: step == null ? null : ErrorDescription(step),
    ),
  );
}

Future<void> guardStartupStep(
  String step,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error, stack) {
    reportAppError(error, stack, step);
  }
}

class BrokenWidgetNotice extends StatelessWidget {
  const BrokenWidgetNotice({super.key});

  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'Не удалось показать этот раздел',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: Color(0xFF64748B),
            decoration: TextDecoration.none,
          ),
        ),
      ),
    ),
  );
}

class StartupFailureApp extends StatefulWidget {
  const StartupFailureApp({super.key, required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  State<StartupFailureApp> createState() => _StartupFailureAppState();
}

class _StartupFailureAppState extends State<StartupFailureApp> {
  bool _busy = false;

  Future<void> _retry() async {
    setState(() => _busy = true);
    await widget.onRetry();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'Не удалось запустить приложение',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Попробуйте ещё раз. Если не поможет, перезапустите '
                  'приложение или обратитесь в IT-службу.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy ? null : _retry,
                  child: Text(_busy ? 'Запуск…' : 'Повторить'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
