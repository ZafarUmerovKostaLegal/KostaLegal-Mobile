import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/widgets/adaptive_controls.dart';
import '../../../../../../core/widgets/app_icon.dart';
import '../../core/adaptive.dart';
import '../../core/files/file_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../state/chats_cubit.dart';
import '../../state/settings_cubit.dart';
import '../../widgets/adaptive_panel.dart';
import '../../widgets/avatar.dart';
import '../../widgets/kosta_logo.dart';
import '../../widgets/section_card.dart';
import 'settings_section.dart';

const _serverNote =
    'Сохраняется на устройстве. Сервер пока не учитывает эту настройку.';

class SettingsSectionPage extends StatelessWidget {
  const SettingsSectionPage({super.key, required this.section});

  final SettingsSection section;

  @override
  Widget build(BuildContext context) {
    final wide = Adaptive.isWide(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !wide,
        titleSpacing: wide ? 24 : 0,
        title: Text(
          section.title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, s) {
          final cubit = context.read<SettingsCubit>();
          return ListView(
            primary: false,
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: switch (section) {
                      SettingsSection.profile => [_ProfileForm(initial: s)],
                      SettingsSection.notifications => _notifications(
                        context,
                        s,
                        cubit,
                      ),
                      SettingsSection.privacy => _privacy(s, cubit),
                      SettingsSection.chats => _chats(context, s, cubit),
                      SettingsSection.folders => [
                        _FoldersEditor(state: s, cubit: cubit),
                      ],
                      SettingsSection.advanced => _advanced(context, s, cubit),
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _switch(
    SettingsState s,
    SettingsCubit cubit,
    String key,
    String title, {
    String? subtitle,
    bool enabled = true,
  }) {
    return SwitchListTile.adaptive(
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      value: s.flag(key),
      onChanged: enabled ? (v) => cubit.set(key, v) : null,
    );
  }

  List<Widget> _chats(
    BuildContext context,
    SettingsState s,
    SettingsCubit cubit,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final colors = ChatColors.of(context);
    return [
      SectionCard(
        title: 'Тема',
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: AppSegmentedControl<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('Как в системе'),
                ),
                ButtonSegment(value: ThemeMode.light, label: Text('Дневная')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Ночная')),
              ],
              selected: {s.themeMode},
              onSelectionChanged: (v) => cubit.setThemeMode(v.first),
            ),
          ),
        ],
      ),
      SectionCard(
        title: 'Основной цвет',
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (var i = 0; i < kAccents.length; i++)
                  Tooltip(
                    message: kAccents[i].$1,
                    child: InkWell(
                      onTap: () => cubit.set(K.accent, i),
                      customBorder: const CircleBorder(),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: kAccents[i].$2,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: s.accentIndex == i
                                ? scheme.onSurface
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: s.accentIndex == i
                            ? const AppIcon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 22,
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      SectionCard(
        title: 'Размер текста сообщений',
        children: [
          Row(
            children: [
              const SizedBox(width: 20),
              const Text('А', style: TextStyle(fontSize: 14)),
              Expanded(
                child: Slider.adaptive(
                  value: s.textScale,
                  min: 0.85,
                  max: 1.4,
                  divisions: 11,
                  label: '${(s.textScale * 100).round()}%',
                  onChanged: (v) => cubit.set(K.textScale, v),
                ),
              ),
              const Text('А', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 20),
            ],
          ),
          Container(
            color: colors.background,
            padding: const EdgeInsets.all(16),
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: colors.bubbleOut,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Договор согласован, отправляю на подпись.',
                style: TextStyle(
                  color: colors.onBubbleOut,
                  fontSize: 16 * s.textScale,
                  height: 1.35,
                ),
              ),
            ),
          ),
        ],
      ),
      SectionCard(
        title: 'Вид',
        children: [
          _switch(
            s,
            cubit,
            K.wideChat,
            'Чат на всю ширину окна',
            subtitle: 'Выключите, чтобы лента держалась по центру',
          ),
          _switch(s, cubit, K.compactList, 'Компактный список чатов'),
          _switch(s, cubit, K.animations, 'Анимация интерфейса'),
        ],
      ),
      SectionCard(
        title: 'Ввод',
        footer:
            'Shift+Enter — новая строка. Действует при работе '
            'с физической клавиатурой.',
        children: [_switch(s, cubit, K.enterToSend, 'Отправлять по Enter')],
      ),
    ];
  }

  List<Widget> _notifications(
    BuildContext context,
    SettingsState s,
    SettingsCubit cubit,
  ) {
    final on = s.notificationsEnabled;

    return [
      SectionCard(
        title: 'Уведомления',
        footer: 'Уведомления приходят, пока приложение запущено.',
        children: [
          SwitchListTile.adaptive(
            title: const Text('Уведомления о сообщениях'),
            value: s.notificationsEnabled,
            onChanged: (value) => cubit.set(K.notifications, value),
          ),
          _switch(
            s,
            cubit,
            K.showPreview,
            'Показывать текст сообщения',
            enabled: on,
          ),
          _switch(s, cubit, K.sound, 'Звук', enabled: on),
        ],
      ),
      SectionCard(
        title: 'Чаты',
        children: [
          _switch(s, cubit, K.notifyDirect, 'Личные чаты', enabled: on),
          _switch(s, cubit, K.notifyGroups, 'Группы', enabled: on),
          _switch(s, cubit, K.notifyChannels, 'Каналы', enabled: on),
        ],
      ),
      SectionCard(
        title: 'Счётчик',
        children: [_switch(s, cubit, K.countMuted, 'Учитывать чаты без звука')],
      ),
    ];
  }

  List<Widget> _privacy(SettingsState s, SettingsCubit cubit) {
    const options = {
      'all': 'Все',
      'contacts': 'Мои контакты',
      'nobody': 'Никто',
    };
    final current = options.containsKey(s.text(K.lastSeen))
        ? s.text(K.lastSeen)
        : 'all';
    return [
      SectionCard(
        title: 'Кто видит время последнего входа',
        children: [
          for (final e in options.entries)
            ListTile(
              title: Text(e.value),
              trailing: e.key == current
                  ? const AppIcon(Icons.check_rounded, size: 24)
                  : null,
              onTap: () => cubit.set(K.lastSeen, e.key),
            ),
        ],
      ),
      SectionCard(
        title: 'Сообщения',
        footer: _serverNote,
        children: [
          _switch(s, cubit, K.readReceipts, 'Отчёты о прочтении'),
          _switch(s, cubit, K.showTyping, 'Показывать, что я печатаю'),
        ],
      ),
    ];
  }

  List<Widget> _advanced(
    BuildContext context,
    SettingsState s,
    SettingsCubit cubit,
  ) {
    final scheme = Theme.of(context).colorScheme;

    void done(String text) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }

    return [
      SectionCard(
        title: 'Автозагрузка медиа',
        footer: _serverNote,
        children: [
          _switch(s, cubit, K.autoPhotos, 'Фото и изображения'),
          _switch(s, cubit, K.autoFiles, 'Файлы'),
        ],
      ),
      SectionCard(
        title: 'Сброс',
        children: [
          ListTile(
            leading: AppIcon(
              Icons.settings_backup_restore_rounded,
              color: scheme.error,
            ),
            title: Text(
              'Сбросить все настройки',
              style: TextStyle(color: scheme.error),
            ),
            onTap: () async {
              final ok = await confirmAction(
                context,
                title: 'Сбросить настройки?',
                message:
                    'Профиль, оформление, масштаб, папки и уведомления '
                    'вернутся к значениям по умолчанию. Переписка не пострадает.',
                confirmLabel: 'Сбросить',
              );
              if (!ok) return;
              cubit.reset();
              if (context.mounted) done('Настройки сброшены');
            },
          ),
        ],
      ),
      SectionCard(
        title: 'О приложении',
        children: [
          ListTile(
            leading: const SizedBox(
              width: 25,
              child: Center(child: KostaLogo(height: 26)),
            ),
            title: const Text('Kosta Daily'),
            subtitle: const Text('Корпоративный чат Kosta Legal'),
          ),
        ],
      ),
    ];
  }
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({required this.initial});

  final SettingsState initial;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  late final Map<String, TextEditingController> _fields = {
    for (final key in const [
      K.profileName,
      K.profileRole,
      K.profilePhone,
      K.profileUsername,
    ])
      key: TextEditingController(text: widget.initial.text(key)),
  };

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(
    String key,
    String label, {
    required IconData icon,
    String? hint,
    TextInputType? type,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 2),
      child: TextField(
        controller: _fields[key],
        keyboardType: type,
        style: const TextStyle(fontSize: 16),
        textCapitalization: type == null
            ? TextCapitalization.words
            : TextCapitalization.none,
        decoration: InputDecoration(
          icon: AppIcon(icon, size: 24),
          labelText: label,
          hintText: hint,
          border: InputBorder.none,
        ),
        onChanged: (v) => context.read<SettingsCubit>().set(key, v),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SettingsCubit>();
    final s = context.watch<SettingsCubit>().state;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Center(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Avatar(
                label: context.select<ChatsCubit, String>(
                  (c) => c.state.me.name,
                ),
                color: s.accent,
                size: 110,
                imagePath: s.profileAvatar,
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: IconButton.filled(
                  tooltip: 'Выбрать фото',
                  icon: const AppIcon(Icons.photo_camera_outlined, size: 20),
                  onPressed: () async {
                    final file = await FileService.pickImage();
                    if (file != null) cubit.set(K.profileAvatar, file.path);
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: s.profileAvatar == null
              ? const SizedBox(height: 16)
              : TextButton(
                  onPressed: () => cubit.set(K.profileAvatar, null),
                  child: const Text('Убрать фото'),
                ),
        ),
        SectionCard(
          title: 'О себе',
          children: [
            _field(
              K.profileName,
              'Имя и фамилия',
              icon: Icons.person_outline_rounded,
              hint: 'Как в учётной записи',
            ),
            _field(
              K.profileRole,
              'Должность',
              icon: Icons.work_outline_rounded,
            ),
          ],
        ),
        SectionCard(
          title: 'Контакты',
          footer: 'Изменения сохраняются автоматически.',
          children: [
            _field(
              K.profilePhone,
              'Телефон',
              icon: Icons.phone_outlined,
              hint: '+998 90 123 45 67',
              type: TextInputType.phone,
            ),
            _field(
              K.profileUsername,
              'Имя пользователя',
              icon: Icons.alternate_email_rounded,
              hint: 'например, a.karimova',
              type: TextInputType.text,
            ),
          ],
        ),
      ],
    );
  }
}

class _FoldersEditor extends StatelessWidget {
  const _FoldersEditor({required this.state, required this.cubit});

  final SettingsState state;
  final SettingsCubit cubit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final order = state.folderOrder;
    final hidden = state.hiddenFolders;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Band(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Text(
            'Мои папки',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: scheme.primary,
            ),
          ),
        ),
        ReorderableListView(
          shrinkWrap: true,
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorder: (oldIndex, newIndex) {
            final next = List<ChatFolder>.of(order);
            if (newIndex > oldIndex) newIndex--;
            next.insert(newIndex, next.removeAt(oldIndex));
            cubit.setFolderOrder(next);
          },
          children: [
            for (var i = 0; i < order.length; i++)
              Material(
                key: ValueKey(order[i].name),
                type: MaterialType.transparency,
                child: ListTile(
                  leading: ReorderableDragStartListener(
                    index: i,
                    child: const MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: AppIcon(Icons.drag_indicator_rounded, size: 25),
                    ),
                  ),
                  title: Text(order[i].label),
                  subtitle: order[i] == ChatFolder.all
                      ? const Text('Показывается всегда')
                      : null,
                  trailing: order[i] == ChatFolder.all
                      ? null
                      : Switch.adaptive(
                          value: !hidden.contains(order[i].name),
                          onChanged: (v) => cubit.setFolderVisible(order[i], v),
                        ),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          child: Text(
            'Перетащите за значок слева, чтобы изменить порядок вкладок. '
            'Между папками можно переключаться свайпом.',
            style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
