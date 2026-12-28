import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import 'device_request_cubit.dart';

class DeviceRequestHost extends StatefulWidget {
  const DeviceRequestHost({
    super.key,
    required this.cubit,
    required this.navigator,
    required this.child,
  });

  final DeviceRequestCubit cubit;
  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  @override
  State<DeviceRequestHost> createState() => _DeviceRequestHostState();
}

class _DeviceRequestHostState extends State<DeviceRequestHost> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    if (widget.cubit.state is! DeviceIdle) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    }
  }

  Future<void> _show() async {
    final context = widget.navigator.currentContext;
    if (_open || context == null || widget.cubit.state is DeviceIdle) return;
    _open = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => DeviceRequestDialog(cubit: widget.cubit),
    );
    _open = false;
    if (mounted) await _show();
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<DeviceRequestCubit, DeviceRequestState>(
        bloc: widget.cubit,
        listener: (_, state) {
          if (state is! DeviceIdle) _show();
        },
        child: widget.child,
      );
}

class DeviceRequestDialog extends StatefulWidget {
  const DeviceRequestDialog({super.key, required this.cubit});

  final DeviceRequestCubit cubit;

  @override
  State<DeviceRequestDialog> createState() => _DeviceRequestDialogState();
}

class _DeviceRequestDialogState extends State<DeviceRequestDialog> {
  final _number = TextEditingController();

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = widget.cubit;
    return PopScope(
      canPop: false,
      child: BlocConsumer<DeviceRequestCubit, DeviceRequestState>(
        bloc: cubit,
        listener: (context, state) {
          if (state is DeviceIdle) Navigator.of(context).pop();
          if (state is DeviceNumberEntry && !state.busy) _number.clear();
        },
        builder: (context, state) => switch (state) {
          DeviceIdle() => const SizedBox.shrink(),
          DeviceAsk(:final request) => _dialog(
            title: 'Это вы входите в Kosta Daily?',
            text:
                'Новое устройство'
                '${request.label.isEmpty ? '' : ' (${request.label})'} просит '
                'доступ к вашим зашифрованным чатам. Если это не вы, '
                'отклоните запрос.',
            actions: [
              _button('Нет, отклонить', cubit.reject),
              _button('Да, это я', cubit.accept, primary: true),
            ],
          ),
          DeviceWaiting() => _dialog(
            title: 'Ждём новое устройство',
            text:
                'Не закрывайте Kosta Daily на нём. Сейчас там появится число.',
            actions: [_button('Отмена', cubit.cancel)],
          ),
          DeviceNumberEntry(:final tries, :final busy) => _dialog(
            title: 'Введите число с нового устройства',
            input: ListenableBuilder(
              listenable: _number,
              builder: (context, _) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    label: 'Число из шести цифр',
                    child: TextField(
                      controller: _number,
                      autofocus: true,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 6,
                      ),
                    ),
                  ),
                  if (tries > 0) ...[
                    const SizedBox(height: 10),
                    const AppHint(
                      'Число не совпало. Проверьте его и введите ещё раз.',
                      error: true,
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              _button('Отмена', cubit.cancel),
              ListenableBuilder(
                listenable: _number,
                builder: (context, _) => _button(
                  'Подтвердить',
                  busy || _number.text.length != 6
                      ? null
                      : () => cubit.submit(_number.text),
                  primary: true,
                ),
              ),
            ],
          ),
          DeviceEnd(:final title, :final text) => _dialog(
            title: title,
            text: text,
            actions: [_button('Понятно', cubit.finish, primary: true)],
          ),
        },
      ),
    );
  }

  Widget _dialog({
    required String title,
    required List<Widget> actions,
    String? text,
    Widget? input,
  }) => AlertDialog.adaptive(
    title: Text(title),
    content: input == null
        ? Text(text!)
        : Material(type: MaterialType.transparency, child: input),
    actions: actions,
  );

  Widget _button(
    String label,
    VoidCallback? onPressed, {
    bool primary = false,
  }) => TextButton(
    onPressed: onPressed,
    child: Text(
      label,
      style: TextStyle(fontWeight: primary ? FontWeight.w700 : FontWeight.w500),
    ),
  );
}
