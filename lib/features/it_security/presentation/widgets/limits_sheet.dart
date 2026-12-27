import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/security_logic.dart';
import '../../domain/security_models.dart';
import '../bloc/security_cubit.dart';
import '../security_ui.dart';
import 'security_filter_sheet.dart';

Future<void> showLimitsSheet(BuildContext context) {
  final cubit = context.read<SecurityCubit>();
  return showAppSheet<void>(
    context: context,
    builder: (_) =>
        BlocProvider.value(value: cubit, child: const _LimitsSheet()),
  );
}

String _megabytes(int? limit) => limit == null ? 'не задан' : '$limit МБ';

class _LimitsSheet extends StatefulWidget {
  const _LimitsSheet();

  @override
  State<_LimitsSheet> createState() => _LimitsSheetState();
}

class _LimitsSheetState extends State<_LimitsSheet> {
  late GuardUser? _user = context.read<SecurityCubit>().state.user;

  Future<void> _pick(SecurityState state) async {
    final limits = state.limits.data ?? const [];
    final choice = await pickGuardUser(
      context,
      state.users,
      current: _user,
      all: 'Не выбран',
      hint: (user) => user == null
          ? null
          : '${user.host} · ${_megabytes(userLimit(limits, user))}',
    );
    if (choice != null && mounted) setState(() => _user = choice.user);
  }

  String _ownNote(List<GuardLimit> limits) {
    final own = userLimit(limits, _user);
    final shared = sharedLimit(limits);
    if (own != null) {
      return 'Свой лимит: $own МБ в день. Пустое поле возвращает общий.';
    }
    return shared == null
        ? 'Своего лимита нет, отправка блокируется.'
        : 'Своего лимита нет, действует общий: $shared МБ в день.';
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<SecurityCubit, SecurityState>(
        builder: (context, state) {
          final limits = state.limits.data;
          final user = _user;
          final shared = limits == null ? null : sharedLimit(limits);
          return AppSheetLayout(
            header: const AppSheetHeader(
              icon: Icons.tune_rounded,
              title: 'Лимит отправки',
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppHint(
                  'Сколько мегабайт можно отправить за день. Файл больше '
                  'остатка блокируется.',
                ),
                const SizedBox(height: 14),
                if (state.limits.error case final error?)
                  AppErrorBanner(
                    error,
                    onRetry: context.read<SecurityCubit>().loadLimits,
                  ),
                if (limits == null)
                  if (state.limits.loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: AppSpinner()),
                    )
                  else
                    const SizedBox.shrink()
                else ...[
                  _LimitEditor(
                    key: const ValueKey('shared'),
                    title: 'Для всех',
                    note: shared == null
                        ? 'Лимита нет: отправка заблокирована у всех, у кого '
                              'нет своего.'
                        : 'Сейчас для всех: $shared МБ в день.',
                    hint: 'Блокировать',
                    user: null,
                    current: shared,
                  ),
                  const SizedBox(height: 20),
                  AppLabeledField(
                    label: 'Для пользователя',
                    child: AppPickerField(
                      value: user == null ? null : userLine(user),
                      placeholder: 'Выберите пользователя',
                      onTap: () => _pick(state),
                    ),
                  ),
                  if (user != null) ...[
                    const SizedBox(height: 14),
                    _LimitEditor(
                      key: ValueKey(user.id),
                      title: user.login,
                      note: _ownNote(limits),
                      hint: 'Общий',
                      user: user,
                      current: userLimit(limits, user),
                    ),
                  ],
                ],
              ],
            ),
            footer: const AppSheetCancelButton(label: 'Закрыть'),
          );
        },
      );
}

class _LimitEditor extends StatefulWidget {
  const _LimitEditor({
    super.key,
    required this.title,
    required this.note,
    required this.hint,
    required this.user,
    required this.current,
  });

  final String title;
  final String note;
  final String hint;
  final GuardUser? user;
  final int? current;

  @override
  State<_LimitEditor> createState() => _LimitEditorState();
}

class _LimitEditorState extends State<_LimitEditor> {
  late final _text = TextEditingController(text: '${widget.current ?? ''}');
  bool _busy = false;
  String? _message;
  bool _failed = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _say(String? message, {bool failed = false}) => setState(() {
    _message = message;
    _failed = failed;
    _busy = false;
  });

  Future<void> _save() async {
    final input = parseLimit(_text.text);
    if (input.error case final error?) return _say(error, failed: true);
    final cubit = context.read<SecurityCubit>();
    if (widget.user == null &&
        input.megabytes == null &&
        widget.current != null) {
      final sure = await showAppConfirmSheet(
        context: context,
        title: 'Убрать общий лимит?',
        message:
            'Отправка файлов будет заблокирована у всех, кому не задан свой '
            'лимит.',
        confirmLabel: 'Заблокировать',
        icon: Icons.block_rounded,
        danger: true,
      );
      if (!sure || !mounted) return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final error = await cubit.saveLimit(widget.user, input.megabytes);
    if (mounted) _say(error ?? 'Сохранено', failed: error != null);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppLabeledField(
        label: '${widget.title}, МБ в день',
        child: AppTextField(
          controller: _text,
          hint: widget.hint,
          keyboard: TextInputType.number,
          maxLength: 6,
        ),
      ),
      const SizedBox(height: 6),
      AppHint(widget.note),
      if (_message case final message?) ...[
        const SizedBox(height: 6),
        AppHint(message, error: _failed),
      ],
      const SizedBox(height: 10),
      FilledButton(
        onPressed: _busy ? null : _save,
        style: appButtonStyle,
        child: _busy
            ? const SizedBox.square(
                dimension: 18,
                child: AppSpinner(strokeWidth: 2),
              )
            : const Text('Сохранить'),
      ),
    ],
  );
}
