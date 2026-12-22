import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../widgets/auth_ambient_background.dart';
import '../widgets/kosta_logo.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _logoController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  double _screenOpacity = 1;

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _logoScale = Tween<double>(begin: 0.72, end: 1).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutBack),
    );
    _logoOpacity = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: const Interval(0, 0.6, curve: Curves.easeOut),
      ),
    );

    context.read<AuthBloc>().add(const AuthCheckRequested());
    _startSequence();
  }

  Future<void> _startSequence() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;

    unawaited(_logoController.forward());
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;

    final authState = await _resolveAuthState(context.read<AuthBloc>());
    if (!mounted) return;

    setState(() => _screenOpacity = 0);
    await Future<void>.delayed(const Duration(milliseconds: 380));
    if (!mounted) return;

    final next = authState is AuthAuthenticated
        ? AppRoutes.home
        : AppRoutes.login;
    context.go(next);
  }

  Future<AuthState> _resolveAuthState(AuthBloc bloc) async {
    final current = bloc.state;
    if (current is AuthAuthenticated || current is AuthUnauthenticated) {
      return current;
    }

    try {
      return await bloc.stream
          .where(
            (state) =>
                state is AuthAuthenticated || state is AuthUnauthenticated,
          )
          .first
          .timeout(const Duration(seconds: 10));
    } on TimeoutException {
      return const AuthUnauthenticated();
    }
  }

  @override
  void dispose() {
    _logoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AuthAmbientBackground(
        child: AnimatedOpacity(
          opacity: _screenOpacity,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeInCubic,
          child: Center(
            child: AnimatedBuilder(
              animation: _logoController,
              builder: (context, child) {
                return Opacity(
                  opacity: _logoOpacity.value,
                  child: Transform.scale(scale: _logoScale.value, child: child),
                );
              },
              child: const KostaLogo(height: 96),
            ),
          ),
        ),
      ),
    );
  }
}
