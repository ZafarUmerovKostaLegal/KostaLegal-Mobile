import 'package:flutter/material.dart';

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

const Map<String, String> _stickers = {
  'Деловые': '👍 🤝 ✅ ❌ ⏳ 📎 📅 📝 ⚖️ 💼 🎯 🚀 💡 🔥 💯 🙏',
  'Эмоции': '😀 😂 😊 😎 🤔 😅 😮 😢 😡 🥳 🫡 😴 🙄 😍 🤯 😬',
  'Поздравления': '🎉 🎁 🏆 🥇 👏 🙌 ❤️ ⭐ ☕ 🍰 🌸 ✨',
};

class EmojiPanel extends StatefulWidget {
  const EmojiPanel({super.key, required this.onEmoji, required this.onSticker});

  final ValueChanged<String> onEmoji;
  final ValueChanged<String> onSticker;

  @override
  State<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends State<EmojiPanel> {
  bool _stickersTab = false;
  int _category = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final source = _stickersTab ? _stickers : _emoji;
    final names = source.keys.toList();
    final category = _category.clamp(0, names.length - 1).toInt();
    final items = source[names[category]]!.split(' ');
    final extent = _stickersTab ? 76.0 : 44.0;

    final screen = MediaQuery.sizeOf(context).height;
    return SizedBox(
      height: (screen * 0.42).clamp(170.0, 300.0),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 0, 4),
            child: Row(
              children: [
                _Tab(
                  label: 'Эмодзи',
                  selected: !_stickersTab,
                  onTap: () => setState(() {
                    _stickersTab = false;
                    _category = 0;
                  }),
                ),
                const SizedBox(width: 6),
                _Tab(
                  label: 'Стикеры',
                  selected: _stickersTab,
                  onTap: () => setState(() {
                    _stickersTab = true;
                    _category = 0;
                  }),
                ),
                const SizedBox(width: 12),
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
                        for (var i = 0; i < names.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: _Tab(
                              label: names[i],
                              selected: i == category,
                              subtle: true,
                              onTap: () => setState(() => _category = i),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: GridView.builder(
              key: ValueKey('$_stickersTab-$category'),
              primary: false,
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: extent,
              ),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final item = items[i];
                return InkWell(
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                  onTap: () => _stickersTab
                      ? widget.onSticker(item)
                      : widget.onEmoji(item),
                  child: Center(
                    child: Text(
                      item,
                      style: TextStyle(
                        fontSize: _stickersTab ? 44 : 26,
                        height: 1.1,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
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
