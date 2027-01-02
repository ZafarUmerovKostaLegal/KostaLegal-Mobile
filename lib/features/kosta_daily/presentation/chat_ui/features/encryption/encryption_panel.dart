import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/error/exceptions.dart';
import '../../../../../../core/files/file_device.dart';
import '../../../../../../core/widgets/adaptive_controls.dart';
import '../../../../../../core/widgets/app_controls.dart';
import '../../../../../../core/widgets/app_search_sheet.dart';
import '../../../../domain/entities/chat_encryption.dart';
import '../../../../domain/repositories/chat_encryption_repository.dart';
import '../../../bloc/kosta_daily_bloc.dart';
import '../../../bloc/kosta_daily_state.dart';
import '../../../encryption/encryption_cubit.dart';
import '../../models/models.dart';
import '../../state/chats_cubit.dart';
import '../../widgets/adaptive_panel.dart';
import '../../widgets/section_card.dart';

Future<void> showEncryptionPanel(
  BuildContext context, {
  Chat? chat,
  FileDevice device = const PlatformFileDevice(),
}) => showAdaptivePanel<void>(
  context,
  builder: (_) => EncryptionPanel(chat: chat, device: device),
);

String _nameOf(BuildContext context, int userId) {
  final state = context.read<KostaDailyBloc>().state;
  if (state is KostaDailyReady && state.meId == userId) {
    return context.read<ChatsCubit>().state.me.name;
  }
  final known = context.read<ChatsCubit>().state.user('$userId')?.name;
  if (known != null && known.isNotEmpty) return known;
  return state is KostaDailyReady
      ? state.labelFor(userId)
      : 'Сотрудник $userId';
}

mixin _Working<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;

  ChatEncryptionRepository get repository =>
      context.read<EncryptionCubit>().repository;

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    String? problem;
    try {
      await action();
    } catch (e) {
      problem = userErrorText(e);
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      error = problem;
    });
  }

  Widget get problem => error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 10),
          child: AppHint(error!, error: true),
        );
}

class EncryptionPanel extends StatelessWidget {
  const EncryptionPanel({super.key, this.chat, required this.device});

  final Chat? chat;
  final FileDevice device;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<EncryptionCubit, ChatEncryptionStatus?>(
    builder: (context, status) => Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text(
          (status ?? const ChatEncryptionStatus()).title,
          style: const TextStyle(fontSize: 17),
        ),
      ),
      body: ListView(
        primary: false,
        padding: EdgeInsets.only(
          bottom: 24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: switch (status?.phase) {
          null => const [
            Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: AppSpinner()),
            ),
          ],
          ChatEncryptionPhase.off when status!.canManage => [
            _CompanyKeySetup(device: device),
          ],
          ChatEncryptionPhase.off => const [
            _Section(
              children: [_Text('Шифрование ещё не включено администратором.')],
            ),
          ],
          ChatEncryptionPhase.setup => const [_IdentitySetup()],
          ChatEncryptionPhase.locked when status!.autoKeys => const [
            _WaitingForKey(),
            _SavedCode(),
          ],
          ChatEncryptionPhase.locked => const [_FromDevice(), _FromCode()],
          ChatEncryptionPhase.ready => [
            if (chat case final chat? when chat.room?.canBeEncrypted ?? false)
              _RoomSection(chat: chat, autoKeys: status!.autoKeys),
            if (status!.autoKeys) ...[
              const _Section(
                title: 'Ваши устройства',
                children: [
                  _Text(
                    'Чаты открываются на любом устройстве сразу после входа в '
                    'аккаунт. Ключи хранит сервер компании.',
                  ),
                ],
              ),
              if (status.canManage && status.hasCompanyKey)
                _KeepKeys(device: device),
            ] else ...[
              if (status.canManage) _ReissueSection(device: device),
              _RecoveryCode(exists: status.hasRecoveryCode, device: device),
              _ThisDevice(hasCode: status.hasRecoveryCode),
            ],
          ],
        },
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: title,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    ],
  );
}

class _Text extends StatelessWidget {
  const _Text(this.text, {this.warning = false});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14.5,
          height: 1.4,
          fontWeight: warning ? FontWeight.w600 : FontWeight.w400,
          color: warning ? scheme.error : scheme.onSurface,
        ),
      ),
    );
  }
}

class _CodeCard extends StatefulWidget {
  const _CodeCard({required this.code, required this.device});

  final String code;
  final FileDevice device;

  @override
  State<_CodeCard> createState() => _CodeCardState();
}

class _CodeCardState extends State<_CodeCard> with _Working {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        label: 'Код восстановления',
        child: SelectableText(
          widget.code,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
          ),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          OutlinedButton(
            onPressed: _copy,
            child: Text(_copied ? 'Скопировано' : 'Копировать'),
          ),
          OutlinedButton(
            onPressed: busy
                ? null
                : () => run(
                    () => widget.device.save((
                      name: 'kosta-daily-code.txt',
                      bytes: utf8.encode(
                        'Kosta Daily, код восстановления\r\n\r\n'
                        '${widget.code}\r\n',
                      ),
                    )),
                  ),
            child: const Text('Сохранить файлом'),
          ),
        ],
      ),
      problem,
      const SizedBox(height: 12),
    ],
  );
}

class _CompanyKeySetup extends StatefulWidget {
  const _CompanyKeySetup({required this.device});

  final FileDevice device;

  @override
  State<_CompanyKeySetup> createState() => _CompanyKeySetupState();
}

class _CompanyKeySetupState extends State<_CompanyKeySetup> with _Working {
  CompanyKeyDraft? _draft;

  Future<void> _create() => run(() async {
    final draft = await repository.draftCompanyKey();
    final saved = await widget.device.save((
      name: 'kosta-daily-company-key.txt',
      bytes: utf8.encode(draft.fileText),
    ));
    if (saved && mounted) setState(() => _draft = draft);
  });

  Future<void> _confirm() => run(() async {
    final text = await widget.device.pickText();
    if (text != null) await repository.confirmCompanyKey(_draft!, text);
  });

  @override
  Widget build(BuildContext context) => _Section(
    children: [
      const _Text(
        'Сначала нужен ключ компании. С ним вы сможете выдать новый код '
        'сотруднику, который потерял свой, и открыть переписку, если '
        'сотрудник уволился.',
      ),
      const _Text('1. Сохраните файл ключа. На сервер он не попадает.'),
      const _Text(
        '2. Сохраните две копии вне сервера, например на двух флешках в '
        'сейфе.',
      ),
      const _Text(
        '3. Выберите сохранённый файл, чтобы проверить его. После этого ключи '
        'сотрудников создадутся сами.',
      ),
      const _Text(
        'Владелец файла может прочитать любой зашифрованный чат. Потерянный '
        'файл восстановить нельзя.',
        warning: true,
      ),
      Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          FilledButton(
            onPressed: busy ? null : _create,
            child: Text(
              _draft == null ? 'Сохранить файл ключа' : 'Создать новый файл',
            ),
          ),
          OutlinedButton(
            onPressed: busy || _draft == null ? null : _confirm,
            child: const Text('Проверить файл и включить'),
          ),
        ],
      ),
      problem,
    ],
  );
}

class _IdentitySetup extends StatefulWidget {
  const _IdentitySetup();

  @override
  State<_IdentitySetup> createState() => _IdentitySetupState();
}

class _IdentitySetupState extends State<_IdentitySetup> with _Working {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _create();
    });
  }

  Future<void> _create() => run(repository.createIdentity);

  @override
  Widget build(BuildContext context) => _Section(
    children: [
      _Text(busy ? 'Создаём ваш ключ…' : 'Ключ пока не создан.'),
      FilledButton(
        onPressed: busy ? null : _create,
        child: const Text('Попробовать ещё раз'),
      ),
      problem,
    ],
  );
}

class _WaitingForKey extends StatefulWidget {
  const _WaitingForKey();

  @override
  State<_WaitingForKey> createState() => _WaitingForKeyState();
}

class _WaitingForKeyState extends State<_WaitingForKey> with _Working {
  @override
  Widget build(BuildContext context) => _Section(
    children: [
      const _Text(
        'Откройте Kosta Daily один раз там, где вы уже читаете чаты: на другом '
        'компьютере, в браузере или телефоне. Чаты здесь откроются сами. Потом '
        'для любого нового устройства хватит входа в аккаунт.',
      ),
      const _Text(
        'Если такого устройства нет, обратитесь к администратору. Переписка '
        'сохранится.',
      ),
      FilledButton(
        onPressed: busy ? null : () => run(repository.checkServerKey),
        child: const Text('Проверить ещё раз'),
      ),
      problem,
    ],
  );
}

class _SavedCode extends StatelessWidget {
  const _SavedCode();

  @override
  Widget build(BuildContext context) => const ExpansionTile(
    tilePadding: EdgeInsets.symmetric(horizontal: 20),
    shape: Border(),
    title: Text(
      'У меня есть код восстановления',
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
    ),
    children: [_FromCode(title: null, hint: null)],
  );
}

class _KeepKeys extends StatefulWidget {
  const _KeepKeys({required this.device});

  final FileDevice device;

  @override
  State<_KeepKeys> createState() => _KeepKeysState();
}

class _KeepKeysState extends State<_KeepKeys> with _Working {
  List<int> _waiting = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      run(() async {
        final waiting = await repository.usersWithoutServerKey();
        if (mounted) setState(() => _waiting = waiting);
      });
    });
  }

  String get _names => _waiting.map((id) => _nameOf(context, id)).join(', ');

  Future<void> _connect() => run(() async {
    final text = await widget.device.pickText();
    if (text == null) return;
    final failed = await repository.keepKeysWithCompanyFile(_waiting, text);
    if (!mounted) return;
    setState(() => _waiting = failed);
    if (failed.isNotEmpty) {
      throw EncryptionProblem('Не получилось для: $_names');
    }
  });

  @override
  Widget build(BuildContext context) {
    if (_waiting.isEmpty) {
      return error == null
          ? const SizedBox.shrink()
          : _Section(children: [problem]);
    }
    return _Section(
      title: 'Ещё не подключены',
      children: [
        _Text(
          '$_names. Они подключатся сами, когда откроют приложение на своём '
          'прежнем устройстве. Если его больше нет, один раз выберите файл '
          'ключа компании. Сам файл на сервер не отправляется.',
        ),
        OutlinedButton(
          onPressed: busy ? null : _connect,
          child: const Text('Подключить всех файлом ключа'),
        ),
        problem,
      ],
    );
  }
}

class _FromDevice extends StatefulWidget {
  const _FromDevice();

  @override
  State<_FromDevice> createState() => _FromDeviceState();
}

class _FromDeviceState extends State<_FromDevice> {
  DeviceCancel? _flow;
  String? _digits;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _flow?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    final flow = _flow = DeviceCancel();
    try {
      await context.read<EncryptionCubit>().repository.requestKeyFromDevice((
        digits,
      ) {
        if (mounted && !flow.isCancelled) setState(() => _digits = digits);
      }, flow);
    } catch (error) {
      if (mounted && !flow.isCancelled) {
        setState(() => _error = userErrorText(error));
      }
    }
  }

  void _again() {
    setState(() {
      _digits = null;
      _error = null;
    });
    _start();
  }

  @override
  Widget build(BuildContext context) => _Section(
    title: 'Подтвердить с другого устройства',
    children: [
      if (_error case final error?) ...[
        AppHint(error, error: true),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: _again, child: const Text('Начать заново')),
      ] else if (_digits case final digits?) ...[
        const _Text('Введите это число на том устройстве:'),
        Semantics(
          label: 'Число для подтверждения',
          child: Text(
            digits,
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w700,
              letterSpacing: 4,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ] else
        const _Text(
          'Откройте приложение там, где вы уже читаете чаты: на другом '
          'компьютере, в браузере или телефоне. Там появится вопрос, вы ли '
          'это. Ответьте «Да, это я». Это окно не закрывайте.',
        ),
    ],
  );
}

class _FromCode extends StatefulWidget {
  const _FromCode({
    this.title = 'Другого устройства нет',
    this.hint =
        'Если кода нет, попросите администратора выдать его. Переписка '
        'сохранится.',
  });

  final String? title;
  final String? hint;

  @override
  State<_FromCode> createState() => _FromCodeState();
}

class _FromCodeState extends State<_FromCode> with _Working {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Section(
    title: widget.title,
    children: [
      AppLabeledField(
        label: 'Код восстановления',
        child: AppTextField(
          controller: _code,
          hint: 'XXXXX-XXXXX-XXXXX-XXXXX-XXXXX',
          capitalize: false,
          onChanged: (_) => setState(() {}),
        ),
      ),
      const SizedBox(height: 10),
      if (widget.hint case final hint?) _Text(hint),
      FilledButton(
        onPressed: busy || !isRecoveryCode(_code.text)
            ? null
            : () => run(() => repository.unlockWithCode(_code.text)),
        child: const Text('Открыть чаты'),
      ),
      problem,
    ],
  );
}

class _RoomSection extends StatefulWidget {
  const _RoomSection({required this.chat, required this.autoKeys});

  final Chat chat;
  final bool autoKeys;

  @override
  State<_RoomSection> createState() => _RoomSectionState();
}

class _RoomSectionState extends State<_RoomSection> with _Working {
  ChatRoomEncryption? _room;

  int get _roomId => int.parse(widget.chat.id);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) run(_load);
    });
  }

  Future<void> _load() async {
    final room = await repository.room(_roomId);
    if (mounted) setState(() => _room = room);
  }

  Future<void> _turnOn() => run(() async {
    final chats = context.read<ChatsCubit>();
    final agreed = await confirmAction(
      context,
      title: 'Включить шифрование сейчас?',
      message:
          'Остальные не смогут читать новые сообщения, пока не откроют '
          'обновлённое приложение.',
      confirmLabel: 'Включить',
      destructive: false,
    );
    if (!agreed) return;
    await repository.turnOn(_roomId);
    chats.refresh();
    await _load();
  });

  @override
  Widget build(BuildContext context) {
    final room = _room;
    final waiting = room?.waitingFor
        .map((id) => _nameOf(context, id))
        .join(', ');
    final keys = [
      for (final member in room?.members ?? const <ChatKeyHolder>[])
        if (member.fingerprint case final print?) (member.userId, print),
    ];
    return _Section(
      title: widget.chat.title,
      children: [
        if (room == null)
          error == null
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: AppSpinner(),
                )
              : const SizedBox.shrink()
        else if (!room.supported)
          const _Text(
            'Общий чат и каналы не шифруются: их читают все сотрудники.',
          )
        else if (room.active)
          _Text(
            'Новые сообщения зашифрованы. Сообщения, отправленные раньше, '
            'остались как были.'
            '${waiting!.isEmpty ? '' : ' Пока не увидят переписку: $waiting.'}',
          )
        else if (waiting!.isEmpty)
          const _Text('Шифрование включится со следующим сообщением.')
        else ...[
          _Text(
            'Шифрование включится, когда все участники хотя бы раз откроют '
            'обновлённое приложение. Ждём: $waiting.',
          ),
          OutlinedButton(
            onPressed: busy ? null : _turnOn,
            child: const Text('Включить сейчас'),
          ),
        ],
        if (!widget.autoKeys && (room?.supported ?? false) && keys.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            title: const Text(
              'Проверить ключи',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            ),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Text(
                'Сверьте цифры с коллегой по телефону. Если они совпали, ключ '
                'не подменён.',
              ),
              for (final (userId, print) in keys)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _nameOf(context, userId),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        print,
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        problem,
      ],
    );
  }
}

class _ReissueSection extends StatefulWidget {
  const _ReissueSection({required this.device});

  final FileDevice device;

  @override
  State<_ReissueSection> createState() => _ReissueSectionState();
}

class _ReissueSectionState extends State<_ReissueSection> with _Working {
  List<int> _users = const [];
  int? _userId;
  String? _code;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      run(() async {
        final users = await repository.usersWithKeys();
        if (mounted) setState(() => _users = users);
      });
    });
  }

  Future<void> _choose() async {
    final names = [
      for (final id in _users) (id: id, name: _nameOf(context, id)),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final chosen = await showAppSearchSheet<({int id, String name})>(
      context: context,
      title: 'Сотрудник',
      icon: Icons.person_outline_rounded,
      searchHint: 'Поиск сотрудников',
      emptyText: 'Никого не найдено',
      search: (query) => [
        for (final user in names)
          if (user.name.toLowerCase().contains(query.trim().toLowerCase()))
            user,
      ],
      itemBuilder: (context, user, onTap) =>
          ListTile(title: Text(user.name), onTap: onTap),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _userId = chosen.id;
      _code = null;
    });
  }

  Future<void> _issue() => run(() async {
    final text = await widget.device.pickText();
    if (text == null) return;
    final code = await repository.reissueCode(_userId!, text);
    if (mounted) setState(() => _code = code);
  });

  @override
  Widget build(BuildContext context) {
    final userId = _userId;
    return _Section(
      title: 'Новый код для сотрудника',
      children: [
        const _Text(
          'Нужен файл ключа компании. Он читается только в этом окне и никуда '
          'не отправляется.',
        ),
        AppLabeledField(
          label: 'Сотрудник',
          child: AppPickerField(
            value: userId == null ? null : _nameOf(context, userId),
            placeholder: 'Выберите',
            onTap: _choose,
          ),
        ),
        const SizedBox(height: 12),
        if (_code case final code?) ...[
          _CodeCard(code: code, device: widget.device),
          const _Text('Передайте код лично. Старый код больше не действует.'),
        ] else
          OutlinedButton(
            onPressed: busy || userId == null ? null : _issue,
            child: const Text('Выбрать файл ключа'),
          ),
        problem,
      ],
    );
  }
}

class _RecoveryCode extends StatefulWidget {
  const _RecoveryCode({required this.exists, required this.device});

  final bool exists;
  final FileDevice device;

  @override
  State<_RecoveryCode> createState() => _RecoveryCodeState();
}

class _RecoveryCodeState extends State<_RecoveryCode> with _Working {
  final _tail = TextEditingController();
  RecoveryCodeDraft? _draft;

  @override
  void dispose() {
    _tail.dispose();
    super.dispose();
  }

  Future<void> _create() => run(() async {
    final draft = await repository.draftRecoveryCode();
    if (mounted) setState(() => _draft = draft);
  });

  Future<void> _save() => run(() async {
    await _draft!.save();
    if (!mounted) return;
    _tail.clear();
    setState(() => _draft = null);
  });

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return _Section(
      title: 'Код восстановления',
      children: [
        _Text(
          widget.exists
              ? 'Код есть. Если вы его потеряли, создайте новый: старый '
                    'перестанет действовать.'
              : 'Необязательно. С кодом вы откроете чаты на новом устройстве, '
                    'даже если других под рукой нет.',
        ),
        if (draft == null)
          OutlinedButton(
            onPressed: busy ? null : _create,
            child: Text(widget.exists ? 'Создать новый код' : 'Создать код'),
          )
        else ...[
          _CodeCard(code: draft.code, device: widget.device),
          AppLabeledField(
            label: 'Сохраните код и введите его последние 5 знаков',
            child: AppTextField(
              controller: _tail,
              hint: 'XXXXX',
              capitalize: false,
              formatters: [LengthLimitingTextInputFormatter(5)],
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed:
                busy ||
                    formatRecoveryCode(_tail.text) !=
                        draft.code.substring(draft.code.length - 5)
                ? null
                : _save,
            child: const Text('Код сохранён'),
          ),
        ],
        problem,
      ],
    );
  }
}

class _ThisDevice extends StatefulWidget {
  const _ThisDevice({required this.hasCode});

  final bool hasCode;

  @override
  State<_ThisDevice> createState() => _ThisDeviceState();
}

class _ThisDeviceState extends State<_ThisDevice> with _Working {
  Future<void> _forget() => run(() async {
    final agreed = await confirmAction(
      context,
      title: 'Удалить ключ с этого устройства?',
      message: widget.hasCode
          ? 'Чтобы снова читать зашифрованные чаты здесь, понадобится другое '
                'ваше устройство или код восстановления.'
          : 'Кода восстановления у вас нет. Если это единственное ваше '
                'устройство, вернуть доступ сможет только администратор.',
      confirmLabel: 'Удалить',
    );
    if (agreed) await repository.forgetThisDevice();
  });

  @override
  Widget build(BuildContext context) => _Section(
    title: 'Это устройство',
    children: [
      const _Text(
        'Ключ сохранён здесь. На чужом или общем устройстве удалите его после '
        'работы.',
      ),
      OutlinedButton(
        onPressed: busy ? null : _forget,
        child: const Text('Удалить ключ с устройства'),
      ),
      problem,
    ],
  );
}
