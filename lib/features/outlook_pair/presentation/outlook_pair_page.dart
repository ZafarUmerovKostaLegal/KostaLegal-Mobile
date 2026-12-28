import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/layout/responsive_layout.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_icon.dart';
import '../domain/outlook_pair.dart';
import 'outlook_pair_cubit.dart';

class OutlookPairPage extends StatefulWidget {
  const OutlookPairPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<OutlookPairPage> createState() => _OutlookPairPageState();
}

class _OutlookPairPageState extends State<OutlookPairPage> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  OutlookPairCubit get _cubit => context.read<OutlookPairCubit>();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<OutlookPairCubit, OutlookPairState>(
        builder: (context, state) => ResponsivePageBody(
          edgeToEdge: true,
          child: Builder(
            builder: (context) => ListView(
              padding: PageInsets.list(context),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                const SizedBox(height: 16),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: switch (state.phase) {
                        PairPhase.input => _input(state),
                        PairPhase.done => _done(state),
                        PairPhase.denied => _denied(),
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  List<Widget> _heading(IconData icon, String title, String text) => [
    AppIcon(icon, size: 44, color: Theme.of(context).colorScheme.primary),
    const SizedBox(height: 14),
    Text(
      title,
      textAlign: TextAlign.center,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
    const SizedBox(height: 8),
    Text(text, textAlign: TextAlign.center),
    const SizedBox(height: 20),
  ];

  List<Widget> _error(OutlookPairState state) => [
    if (state.error case final error?) ...[
      AppHint(error, error: true),
      const SizedBox(height: 14),
    ],
  ];

  Widget _main(String label, VoidCallback? onPressed) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    child: Text(label),
  );

  Widget _deny(OutlookPairState state) => TextButton(
    onPressed: state.busy ? null : _cubit.deny,
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.error,
      minimumSize: const Size.fromHeight(46),
    ),
    child: const Text('Это не я — отменить код'),
  );

  List<Widget> _input(OutlookPairState state) {
    final request = state.request;
    return [
      ..._heading(
        Icons.mail_outline_rounded,
        'Вход в Kosta File для Outlook',
        'Подтвердите вход, если код совпадает с кодом в Outlook на вашем '
            'телефоне или компьютере.',
      ),
      AppLabeledField(
        label: 'Код из Outlook',
        child: AppTextField(
          controller: _code,
          hint: 'ABCD-EFGH',
          formatters: const [PairCodeFormatter()],
          onChanged: _cubit.setCode,
        ),
      ),
      if (request != null) ...[
        if (request.device.isNotEmpty) Text('Устройство: ${request.device}'),
        if (request.address.isNotEmpty) ...[
          const SizedBox(height: 4),
          AppHint(
            request.sameNetwork
                ? 'Сеть: ${request.address} — та же сеть, что у вас'
                : 'Сеть: ${request.address} — другая сеть. Подтверждайте, '
                      'только если это ваше устройство',
            error: !request.sameNetwork,
          ),
        ],
        const SizedBox(height: 14),
      ],
      ..._error(state),
      _main(
        state.busy ? 'Подождите…' : 'Подтвердить вход',
        state.ready && !state.busy ? _cubit.confirm : null,
      ),
      const SizedBox(height: 12),
      const AppHint(
        'Не подтверждайте код, который вам прислал кто-то другой: он получит '
        'доступ к вашим файлам.',
      ),
      if (state.ready) _deny(state),
    ];
  }

  List<Widget> _done(OutlookPairState state) => [
    ..._heading(
      Icons.check_circle_outline_rounded,
      'Введите это число в Outlook',
      'Вход выполнится, только когда вы введёте число в Outlook на своём '
          'устройстве.',
    ),
    Semantics(
      label: state.number.split('').join(' '),
      excludeSemantics: true,
      child: Text(
        state.number,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 56,
          fontWeight: FontWeight.w800,
          letterSpacing: 6,
        ),
      ),
    ),
    const SizedBox(height: 16),
    const AppHint(
      'Никому не сообщайте это число — ни по телефону, ни в чате. Если число '
      'у вас просят, это мошенники: нажмите «Это не я».',
      error: true,
    ),
    const SizedBox(height: 14),
    ..._error(state),
    _main('Готово', widget.onDone),
    _deny(state),
  ];

  List<Widget> _denied() => [
    ..._heading(
      Icons.block_rounded,
      'Код отменён',
      'Устройство, запросившее код, не сможет войти. Если код вам кто-то '
          'прислал, сообщите в IT отдел.',
    ),
    _main('Закрыть', widget.onDone),
  ];
}

class PairCodeFormatter extends TextInputFormatter {
  const PairCodeFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = cleanPairCode(newValue.text);
    final end = newValue.selection.end;
    final before = end < 0 || end >= newValue.text.length
        ? text
        : cleanPairCode(newValue.text.substring(0, end));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: before.length),
    );
  }
}
