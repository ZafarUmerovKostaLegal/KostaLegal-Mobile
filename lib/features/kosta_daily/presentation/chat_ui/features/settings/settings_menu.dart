import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../../core/widgets/app_icon.dart';
import '../../core/adaptive.dart';
import '../../core/router/app_router.dart';
import '../../state/chats_cubit.dart';
import '../../state/settings_cubit.dart';
import '../../widgets/avatar.dart';
import '../../widgets/kosta_logo.dart';
import '../../widgets/section_card.dart';
import 'settings_section.dart';

class SettingsMenu extends StatelessWidget {
  const SettingsMenu({super.key, this.selected});

  final SettingsSection? selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final content = Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go(Routes.chats)),
        titleSpacing: 0,
        title: const Text(
          'Настройки',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        primary: false,
        children: [
          BlocBuilder<SettingsCubit, SettingsState>(
            buildWhen: (a, b) =>
                a.profileName != b.profileName ||
                a.profileAvatar != b.profileAvatar ||
                a.text(K.profilePhone) != b.text(K.profilePhone) ||
                a.text(K.profileUsername) != b.text(K.profileUsername) ||
                a.accent != b.accent,
            builder: (context, s) {
              final name = context.read<ChatsCubit>().state.me.name;
              final phone = s.text(K.profilePhone).trim();
              final username = s.text(K.profileUsername).trim();
              return InkWell(
                onTap: () =>
                    context.go(Routes.settingsSection(SettingsSection.profile)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
                  child: Row(
                    children: [
                      Avatar(
                        label: name,
                        color: s.accent,
                        size: 80,
                        imagePath: s.profileAvatar,
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              phone.isEmpty ? 'Телефон не указан' : phone,
                              style: TextStyle(
                                fontSize: 15,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            if (username.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                '@$username',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const Band(),
          const SizedBox(height: 6),
          for (final section in SettingsSection.values)
            Material(
              color: selected == section
                  ? scheme.primary.withValues(alpha: 0.1)
                  : Colors.transparent,
              child: ListTile(
                leading: AppIcon(section.icon, size: 25),
                title: Text(section.title),
                onTap: () => context.go(Routes.settingsSection(section)),
              ),
            ),
          const SizedBox(height: 6),
          const Band(),
          const _ScaleControl(),
          const Band(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Row(
              children: [
                const KostaLogo(height: 26),
                const SizedBox(width: 12),
                Text(
                  'Kosta Daily',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (Adaptive.isWide(context)) return content;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(Routes.chats);
      },
      child: content,
    );
  }
}

class _ScaleControl extends StatefulWidget {
  const _ScaleControl();

  @override
  State<_ScaleControl> createState() => _ScaleControlState();
}

class _ScaleControlState extends State<_ScaleControl> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final saved = context.select<SettingsCubit, double>((c) => c.state.uiScale);
    final value = _dragging ?? saved;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                AppIcon(
                  Icons.zoom_in_rounded,
                  size: 25,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 22),
                const Expanded(
                  child: Text(
                    'Масштаб интерфейса',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
                Text(
                  '${(value * 100).round()}%',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Slider.adaptive(
              value: value,
              min: 0.8,
              max: 1.6,
              divisions: 16,
              onChanged: (v) => setState(() => _dragging = v),
              onChangeEnd: (v) {
                context.read<SettingsCubit>().set(K.uiScale, v);
                setState(() => _dragging = null);
              },
            ),
          ),
        ],
      ),
    );
  }
}
