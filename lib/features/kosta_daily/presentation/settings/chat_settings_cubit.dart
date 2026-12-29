import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../chat_ui/models/models.dart';
import 'chat_settings_storage.dart';

abstract final class K {
  static const portalOrder = 'portal.order';

  static const profileName = 'profile.name';
  static const profileRole = 'profile.role';
  static const profilePhone = 'profile.phone';
  static const profileUsername = 'profile.username';
  static const profileAvatar = 'profile.avatar';

  static const themeMode = 'look.themeMode';
  static const accent = 'look.accent';
  static const textScale = 'look.textScale';
  static const compactList = 'look.compactList';
  static const wideChat = 'look.wideChat';
  static const uiScale = 'look.uiScale';
  static const listWidth = 'look.listWidth';

  static const enterToSend = 'chat.enterToSend';
  static const animations = 'chat.animations';
  static const folderOrder = 'chat.folderOrder';

  static const pinnedChats = 'chat.pinnedChats';
  static const hiddenFolders = 'chat.hiddenFolders';
  static const recentStickers = 'chat.recentStickers';

  static const notifications = 'notify.enabled';
  static const showPreview = 'notify.preview';
  static const sound = 'notify.sound';
  static const notifyDirect = 'notify.direct';
  static const notifyGroups = 'notify.groups';
  static const notifyChannels = 'notify.channels';
  static const countMuted = 'notify.countMuted';

  static const lastSeen = 'privacy.lastSeen';
  static const readReceipts = 'privacy.readReceipts';
  static const showTyping = 'privacy.showTyping';

  static const autoPhotos = 'data.autoPhotos';
  static const autoFiles = 'data.autoFiles';
}

const Map<String, Object?> kSettingDefaults = {
  K.profileName: '',
  K.profileRole: '',
  K.profilePhone: '',
  K.profileUsername: '',
  K.themeMode: 'system',
  K.accent: 0,
  K.textScale: 1.0,
  K.compactList: false,
  K.wideChat: true,
  K.uiScale: 1.0,
  K.listWidth: 380.0,
  K.enterToSend: true,
  K.animations: true,
  K.notifications: true,
  K.showPreview: true,
  K.sound: true,
  K.notifyDirect: true,
  K.notifyGroups: true,
  K.notifyChannels: true,
  K.countMuted: false,
  K.lastSeen: 'all',
  K.readReceipts: true,
  K.showTyping: true,
  K.autoPhotos: true,
  K.autoFiles: false,
};

const List<(String, Color)> kAccents = [
  ('Фирменный фиолетовый', AppTheme.brand),
  ('Фирменный красный', Color(0xFFC8242A)),
  ('Графит', Color(0xFF374151)),
  ('Изумруд', Color(0xFF1F5F4A)),
  ('Бордо', Color(0xFF6B2D3A)),
  ('Индиго', Color(0xFF3F3D8F)),
  ('Морская волна', Color(0xFF1D5B6B)),
  ('Тёмно-синий', Color(0xFF1F3A5F)),
];

@immutable
class SettingsState {
  const SettingsState([this.values = const {}]);

  final Map<String, Object?> values;

  bool flag(String key) {
    final v = values[key];
    return v is bool ? v : (kSettingDefaults[key] as bool? ?? false);
  }

  String text(String key) {
    final v = values[key];
    return v is String ? v : (kSettingDefaults[key] as String? ?? '');
  }

  double number(String key) {
    final v = values[key];
    return v is num
        ? v.toDouble()
        : ((kSettingDefaults[key] as num?) ?? 0).toDouble();
  }

  ThemeMode get themeMode => switch (text(K.themeMode)) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  int get accentIndex =>
      number(K.accent).round().clamp(0, kAccents.length - 1).toInt();
  Color get accent => kAccents[accentIndex].$2;

  double get textScale => number(K.textScale).clamp(0.85, 1.4).toDouble();
  bool get compactList => flag(K.compactList);

  double get uiScale => number(K.uiScale).clamp(0.8, 1.6).toDouble();

  double get listWidth => number(K.listWidth);
  bool get wideChat => flag(K.wideChat);
  bool get enterToSend => flag(K.enterToSend);
  bool get animations => flag(K.animations);
  bool get notificationsEnabled => flag(K.notifications);
  bool get showPreview => flag(K.showPreview);

  String get profileName {
    final name = text(K.profileName).trim();
    return name.isEmpty ? 'Мой профиль' : name;
  }

  bool get hasCustomProfileName => text(K.profileName).trim().isNotEmpty;

  Set<String> get pinnedChats {
    final saved = values[K.pinnedChats];
    return saved is List ? saved.whereType<String>().toSet() : const {};
  }

  List<String> get recentStickers {
    final saved = values[K.recentStickers];
    return saved is List ? saved.whereType<String>().toList() : const [];
  }

  bool get sound => flag(K.sound);
  bool get notifyDirect => flag(K.notifyDirect);
  bool get notifyGroups => flag(K.notifyGroups);
  bool get notifyChannels => flag(K.notifyChannels);
  bool get countMuted => flag(K.countMuted);

  String? get profileAvatar {
    final v = values[K.profileAvatar];
    return v is String && v.isNotEmpty ? v : null;
  }

  List<ChatFolder> get folderOrder {
    final saved = values[K.folderOrder];
    final result = <ChatFolder>[];
    if (saved is List) {
      for (final name in saved) {
        for (final f in ChatFolder.values) {
          if (f.name == name && !result.contains(f)) result.add(f);
        }
      }
    }
    for (final f in ChatFolder.values) {
      if (!result.contains(f)) result.add(f);
    }
    return result;
  }

  Set<String> get hiddenFolders {
    final saved = values[K.hiddenFolders];
    return saved is List ? saved.whereType<String>().toSet() : const {};
  }

  List<ChatFolder> get visibleFolders {
    final hidden = hiddenFolders;
    return [
      for (final f in folderOrder)
        if (f == ChatFolder.all || !hidden.contains(f.name)) f,
    ];
  }
}

class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit({Map<String, Object?> initial = const {}, this.storage})
    : super(SettingsState(initial));

  final ChatSettingsStorage? storage;

  static Future<SettingsCubit> load({
    ChatSettingsStorage storage = const ChatSettingsStorage(),
  }) async {
    final values = await storage.load();
    return SettingsCubit(initial: values, storage: storage);
  }

  void set(String key, Object? value) {
    final next = Map<String, Object?>.of(state.values);
    if (value == null) {
      next.remove(key);
    } else {
      next[key] = value;
    }
    emit(SettingsState(next));
    storage?.save(next);
  }

  void setThemeMode(ThemeMode mode) => set(K.themeMode, mode.name);

  void togglePinnedChat(String chatId) {
    final pinned = state.pinnedChats.toSet();
    if (!pinned.remove(chatId)) pinned.add(chatId);
    set(K.pinnedChats, pinned.toList());
  }

  void rememberSticker(String id) => set(
    K.recentStickers,
    [
      id,
      for (final other in state.recentStickers)
        if (other != id) other,
    ].take(16).toList(),
  );

  void setFolderOrder(List<ChatFolder> order) =>
      set(K.folderOrder, [for (final f in order) f.name]);

  void setFolderVisible(ChatFolder folder, bool visible) {
    final hidden = state.hiddenFolders.toSet();
    if (visible) {
      hidden.remove(folder.name);
    } else {
      hidden.add(folder.name);
    }
    set(K.hiddenFolders, hidden.toList());
  }

  void reset() {
    emit(const SettingsState());
    storage?.save(const {});
  }
}

typedef ChatSettingsCubit = SettingsCubit;
typedef ChatSettingsState = SettingsState;

abstract final class ChatSettingKey {
  static const compactList = K.compactList;
  static const wideChat = K.wideChat;
  static const listWidth = K.listWidth;
  static const enterToSend = K.enterToSend;
  static const animations = K.animations;
  static const notifications = K.notifications;
  static const showPreview = K.showPreview;
  static const sound = K.sound;
  static const notifyDirect = K.notifyDirect;
  static const notifyGroups = K.notifyGroups;
  static const notifyChannels = K.notifyChannels;
  static const countMuted = K.countMuted;
}
