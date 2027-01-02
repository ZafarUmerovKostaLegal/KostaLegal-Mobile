import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/app_controls.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../widgets/auth_ambient_background.dart';
import '../widgets/login_card.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static const double _cardMaxWidth = 360;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _explain(context.read<AuthBloc>().state);
    });
  }

  void _explain(AuthState state) {
    if (state is! AuthUnauthenticated) return;
    final message = state.message;
    if (message == null) return;
    final auth = context.read<AuthBloc>();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 8),
          persist: false,
          action: state.canRestore
              ? SnackBarAction(
                  label: 'Повторить',
                  onPressed: () => auth.add(const AuthCheckRequested()),
                )
              : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthAuthenticated) {
            context.go(AppRoutes.home);
            return;
          }

          if (state is AuthFailureState) {
            context.showAppMessage(state.message);
          }
          _explain(state);
        },
        builder: (context, state) {
          final isLoading = state is AuthLoading;

          return AuthAmbientBackground(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 600;
                final horizontalPadding = isCompact ? 20.0 : 32.0;
                final cardPadding = isCompact
                    ? const EdgeInsets.fromLTRB(22, 28, 22, 22)
                    : const EdgeInsets.fromLTRB(28, 32, 28, 24);

                return SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                        vertical: 28,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: _cardMaxWidth,
                        ),
                        child: LoginCard(
                          padding: cardPadding,
                          isLoading: isLoading,
                          logoHeight: isCompact ? 44 : 48,
                          onLogin: () => context.read<AuthBloc>().add(
                            const AuthLoginRequested(),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
