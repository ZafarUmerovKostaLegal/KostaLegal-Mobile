import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/repositories/chat_encryption_repository.dart';
import '../../domain/repositories/chat_repository.dart';
import '../bloc/kosta_daily_bloc.dart';
import '../bloc/kosta_daily_event.dart';
import '../bloc/kosta_daily_state.dart';
import '../chat_notification_service.dart';
import '../chat_unread_controller.dart';
import '../encryption/encryption_cubit.dart';
import 'core/motion.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/ui_scale.dart';
import 'state/chats_cubit.dart';
import 'state/settings_cubit.dart';
import 'widgets/kosta_logo.dart';

class KostaDailyScope extends StatefulWidget {
  const KostaDailyScope({
    super.key,
    required this.uri,
    required this.createBloc,
    required this.repository,
    required this.notifications,
    required this.encryption,
    required this.child,
  });

  final Uri uri;
  final KostaDailyBloc Function() createBloc;
  final ChatRepository repository;
  final ChatNotificationSession notifications;
  final ChatEncryptionRepository encryption;
  final Widget child;

  @override
  State<KostaDailyScope> createState() => _KostaDailyScopeState();
}

class _KostaDailyScopeState extends State<KostaDailyScope> {
  late final KostaDailyBloc _bloc = widget.createBloc();
  late final ChatsCubit _chats;
  late final EncryptionCubit _encryption = EncryptionCubit(widget.encryption);
  int? _initialRoomId;
  String? _lastError;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthBloc>().state;
    final user = auth is AuthAuthenticated ? auth.user : null;
    _chats = ChatsCubit(
      bloc: _bloc,
      settings: context.read<SettingsCubit>(),
      myName: user?.displayName ?? '',
    );
    widget.notifications.setSession(onChatPage: true, activeRoomId: null);
    final queryRoom = int.tryParse(widget.uri.queryParameters['room'] ?? '');
    final pending = widget.notifications.consumePendingRoomId();
    _initialRoomId =
        int.tryParse(Routes.chatIdOf(widget.uri) ?? '') ?? queryRoom ?? pending;
    _start();
  }

  void _start() {
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;
    _bloc.add(
      KostaDailyStarted(meId: auth.user.id, initialRoomId: _initialRoomId),
    );
  }

  @override
  void dispose() {
    widget.notifications.setSession(onChatPage: false, activeRoomId: null);
    _encryption.close();
    _chats.close();
    _bloc.close();
    super.dispose();
  }

  void _onBlocState(BuildContext context, KostaDailyState state) {
    if (state is! KostaDailyReady) return;
    widget.notifications.setSession(
      onChatPage: true,
      activeRoomId: state.activeRoomId,
    );
    context.read<ChatUnreadController>().applyRooms(state.rooms);

    final error = state.errorMessage;
    if (error != null && error != _lastError) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
    _lastError = error;
  }

  void _onRoomOpened(BuildContext context, KostaDailyState state) {
    if (state is! KostaDailyReady) return;
    final id = state.activeRoomId?.toString();
    if (id == null) return;
    final router = GoRouter.of(context);
    final current = router.routeInformationProvider.value.uri;
    if (Routes.chatIdOf(current) != id) router.go(Routes.chat(id));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state;
    final appDark = Theme.of(context).brightness == Brightness.dark;
    final dark = switch (settings.themeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => appDark,
    };
    final theme = dark
        ? AppTheme.dark(settings.accent)
        : AppTheme.light(settings.accent);

    return RepositoryProvider<ChatRepository>.value(
      value: widget.repository,
      child: MultiBlocProvider(
        providers: [
          BlocProvider<KostaDailyBloc>.value(value: _bloc),
          BlocProvider<ChatsCubit>.value(value: _chats),
          BlocProvider<EncryptionCubit>.value(value: _encryption),
        ],
        child: MultiBlocListener(
          listeners: [
            BlocListener<KostaDailyBloc, KostaDailyState>(
              listener: _onBlocState,
            ),
            BlocListener<KostaDailyBloc, KostaDailyState>(
              listenWhen: (a, b) =>
                  b is KostaDailyReady &&
                  b.activeRoomId != null &&
                  (a is! KostaDailyReady || a.activeRoomId != b.activeRoomId),
              listener: _onRoomOpened,
            ),
          ],
          child: AnimatedTheme(
            data: theme,
            duration: settings.animations ? Motion.slow : Duration.zero,
            child: UiScale(
              scale: settings.uiScale,
              child: BlocBuilder<KostaDailyBloc, KostaDailyState>(
                buildWhen: (a, b) => a.runtimeType != b.runtimeType,
                builder: (context, state) {
                  if (state is KostaDailyFailure) {
                    return _Failure(message: state.message, onRetry: _start);
                  }
                  if (state is! KostaDailyReady) return const _Loading();
                  return widget.child;
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChatColors.of(context).background,
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            KostaLogo(height: 64),
            SizedBox(height: 24),
            SizedBox(
              width: 24,
              height: 24,
              child: AppSpinner(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: ChatColors.of(context).background,
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go(Routes.home)),
        title: const Text('Kosta Daily'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                Icons.cloud_off_rounded,
                size: 48,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 14),
              const Text(
                'Не удалось загрузить чаты',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              FilledButton(onPressed: onRetry, child: const Text('Повторить')),
            ],
          ),
        ),
      ),
    );
  }
}

Widget Function(Widget child) captureKostaDaily(BuildContext context) {
  final chats = context.read<ChatsCubit>();
  final bloc = context.read<KostaDailyBloc>();
  final repository = context.read<ChatRepository>();
  final encryption = context.read<EncryptionCubit>();
  final theme = Theme.of(context);
  return (child) => RepositoryProvider<ChatRepository>.value(
    value: repository,
    child: MultiBlocProvider(
      providers: [
        BlocProvider<KostaDailyBloc>.value(value: bloc),
        BlocProvider<ChatsCubit>.value(value: chats),
        BlocProvider<EncryptionCubit>.value(value: encryption),
      ],
      child: Theme(data: theme, child: child),
    ),
  );
}
