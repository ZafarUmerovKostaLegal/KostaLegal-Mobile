import 'package:flutter/material.dart';

import '../../../../domain/chat_media.dart';
import '../../core/motion.dart';
import '../../core/theme/app_theme.dart';

const Map<String, String> _emoji = {
  'Смайлы':
      '😀 😃 😄 😁 😆 😅 😂 🙂 🙃 😉 😊 😇 🥰 😍 😘 😋 😛 😜 🤪 🤔 🤨 😐 😑 😶 🙄 😏 😬 😌 😔 😴 🤒 🤕 🥳 😎 🤓 😕 😟 🙁 😮 😯 😲 😳 🥺 😢 😭 😱 😤 😡 🤯 🫡',
  'Жесты':
      '👍 👎 👌 ✌️ 🤞 🤝 🙏 👏 🙌 💪 👋 🤙 ☝️ 👆 👇 👈 👉 ✍️ 🫶 🤲 👀 🧠 🫱 🫲',
  'Работа':
      '💼 📎 📌 📅 📆 🗓️ 📝 📄 📑 📊 📈 📉 🗂️ 📁 📂 🖊️ ✒️ 📧 ✉️ 📞 💻 🖥️ ⌨️ 🖨️ ⏰ ⏳ ⌛ 🔒 🔑 ⚖️ 🏛️ 🧾 💰 💳 🏦 🎯 🚀 💡 🔍',
  'Символы':
      '✅ ☑️ ✔️ ❌ ❗ ❓ ⚠️ 🚫 ⭐ 🔥 💯 ➕ ➖ ➡️ ⬅️ ⬆️ ⬇️ 🔄 🔔 🔕 ❤️ 🧡 💛 💚 💙 💜 🖤 🤍 🔴 🟠 🟡 🟢 🔵',
  'Разное':
      '☕ 🍵 🍽️ 🍕 🍰 🎉 🎁 🏆 🥇 ✈️ 🚗 🏠 🏢 🌍 ☀️ 🌙 ⛅ 🌧️ ❄️ 🌱 🌸 🐱 🐶 ⚽ 🎵 📷 🎬',
};

const _recentTitle = 'Недавние';

enum _Tab { emoji, stickers, gifs }

class EmojiPanel extends StatefulWidget {
  const EmojiPanel({
    super.key,
    required this.onEmoji,
    required this.onSticker,
    required this.onGif,
    this.recentStickers = const [],
  });

  final ValueChanged<String> onEmoji;
  final ValueChanged<String> onSticker;
  final ValueChanged<String> onGif;
  final List<String> recentStickers;

  @override
  State<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends State<EmojiPanel> {
  _Tab _tab = _Tab.emoji;
  int _category = 0;

  void _open(_Tab tab) => setState(() {
    _tab = tab;
    _category = 0;
  });

  late final Map<String, List<ChatSticker>> _stickers = {
    if (widget.recentStickers.isNotEmpty)
      _recentTitle: [for (final id in widget.recentStickers) ?stickerById(id)],
    for (final pack in chatStickerPacks) pack.title: pack.stickers,
  };

  List<String> get _categories => switch (_tab) {
    _Tab.emoji => _emoji.keys.toList(),
    _Tab.stickers => _stickers.keys.toList(),
    _Tab.gifs => const [],
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final names = _categories;
    final screen = MediaQuery.sizeOf(context).height;
    return SizedBox(
      height: (screen * 0.42).clamp(170.0, 300.0),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 0, 4),
            child: Row(
              children: [
                for (final (tab, label) in const [
                  (_Tab.emoji, 'Эмодзи'),
                  (_Tab.stickers, 'Стикеры'),
                  (_Tab.gifs, 'GIF'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _TabButton(
                      label: label,
                      selected: tab == _tab,
                      onTap: () => _open(tab),
                    ),
                  ),
                if (names.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(width: 1, height: 18, color: scheme.outlineVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SizedBox(
                      height: 30,
                      child: ListView(
                        primary: false,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(right: 12),
                        children: [
                          for (final (i, name) in names.indexed)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: _TabButton(
                                label: name,
                                selected: i == _category,
                                subtle: true,
                                onTap: () => setState(() => _category = i),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: switch (_tab) {
              _Tab.emoji => _grid(
                44,
                _emoji[names[_category]]!.split(' '),
                (item) => _Glyph(
                  glyph: item,
                  label: item,
                  size: 26,
                  onTap: () => widget.onEmoji(item),
                ),
              ),
              _Tab.stickers => _grid(
                76,
                _stickers[names[_category]]!,
                (item) => _Glyph(
                  glyph: item.glyph,
                  label: item.label,
                  size: 44,
                  onTap: () => widget.onSticker(item.id),
                ),
              ),
              _Tab.gifs => _grid(
                130,
                chatGifs,
                (item) => Semantics(
                  button: true,
                  label: item.label,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                    onTap: () => widget.onGif(item.url),
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: ChatGifImage(url: item.url, label: item.label),
                    ),
                  ),
                ),
              ),
            },
          ),
        ],
      ),
    );
  }

  Widget _grid<T>(double extent, List<T> items, Widget Function(T item) cell) =>
      GridView.builder(
        key: ValueKey('${_tab.name}-$_category'),
        primary: false,
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: extent,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) => cell(items[i]),
      );
}

class ChatGifImage extends StatelessWidget {
  const ChatGifImage({super.key, required this.url, this.label = 'GIF'});

  final String url;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget placeholder() => Container(
      color: scheme.onSurface.withValues(alpha: 0.06),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        url,
        fit: BoxFit.cover,
        semanticLabel: label,
        gaplessPlayback: true,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : placeholder(),
        errorBuilder: (_, _, _) => placeholder(),
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph({
    required this.glyph,
    required this.label,
    required this.size,
    required this.onTap,
  });

  final String glyph;
  final String label;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radius),
      onTap: onTap,
      child: Center(
        child: Text(glyph, style: TextStyle(fontSize: size, height: 1.1)),
      ),
    ),
  );
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtle = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(8);
    return InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: Motion.fast,
        height: 30,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: selected ? 0.1 : 0),
          borderRadius: radius,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: subtle ? 13 : 13.5,
            fontWeight: FontWeight.w600,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
