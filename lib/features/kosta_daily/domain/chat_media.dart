class ChatSticker {
  const ChatSticker(this.id, this.glyph, this.label);

  final String id;
  final String glyph;
  final String label;
}

class ChatStickerPack {
  const ChatStickerPack(this.title, this.icon, this.stickers);

  final String title;
  final String icon;
  final List<ChatSticker> stickers;
}

class ChatGif {
  const ChatGif(this.id, this.label, this.url);

  final String id;
  final String label;
  final String url;
}

const chatStickerPacks = [
  ChatStickerPack('Эмоции', '😄', [
    ChatSticker('love', '🥰', 'Обожаю'),
    ChatSticker('laugh', '🤣', 'Хохочу'),
    ChatSticker('cool', '😎', 'Круто'),
    ChatSticker('think', '🤔', 'Думаю…'),
    ChatSticker('wow', '🤯', 'Вау!'),
    ChatSticker('party', '🥳', 'Праздник'),
    ChatSticker('cry', '😭', 'Плачу'),
    ChatSticker('sleepy', '😴', 'Сплю'),
    ChatSticker('angry', '😤', 'Злюсь'),
    ChatSticker('shy', '🫣', 'Стесняюсь'),
    ChatSticker('ok-face', '😌', 'Окей'),
    ChatSticker('sunglasses', '🤩', 'В восторге'),
  ]),
  ChatStickerPack('Жесты', '👋', [
    ChatSticker('thumbsup', '👍', 'Класс'),
    ChatSticker('thumbsdown', '👎', 'Не ок'),
    ChatSticker('clap', '👏', 'Аплодисменты'),
    ChatSticker('wave', '👋', 'Привет!'),
    ChatSticker('ok', '👌', 'Ок'),
    ChatSticker('point', '👉', 'Вот'),
    ChatSticker('muscle', '💪', 'Давай!'),
    ChatSticker('pray', '🙏', 'Пожалуйста'),
    ChatSticker('salute', '🫡', 'Принято'),
    ChatSticker('fingers', '🤞', 'Удачи'),
    ChatSticker('highfive', '🙌', 'Отлично'),
    ChatSticker('no', '🙅', 'Нет'),
  ]),
  ChatStickerPack('Офис', '💼', [
    ChatSticker('coffee', '☕', 'Кофе'),
    ChatSticker('rocket', '🚀', 'Старт!'),
    ChatSticker('fire', '🔥', 'Горим'),
    ChatSticker('check', '✅', 'Готово'),
    ChatSticker('cross', '❌', 'Нет'),
    ChatSticker('100', '💯', '100%'),
    ChatSticker('idea', '💡', 'Идея'),
    ChatSticker('report', '📊', 'Отчёт'),
    ChatSticker('clock', '⏰', 'Дедлайн'),
    ChatSticker('star', '⭐', 'Отличная работа'),
    ChatSticker('eyes', '👀', 'Смотрю'),
    ChatSticker('chart', '📈', 'Растём'),
  ]),
  ChatStickerPack('Весёлые', '🎉', [
    ChatSticker('party-popper', '🎉', 'Ура!'),
    ChatSticker('balloon', '🎈', 'Шарик'),
    ChatSticker('cake', '🎂', 'День рождения'),
    ChatSticker('trophy', '🏆', 'Победа'),
    ChatSticker('diamond', '💎', 'Бриллиант'),
    ChatSticker('rainbow', '🌈', 'Радуга'),
    ChatSticker('sparkle', '✨', 'Блеск'),
    ChatSticker('sunflower', '🌻', 'Цветок'),
    ChatSticker('unicorn', '🦄', 'Единорог'),
    ChatSticker('tada', '🎊', 'Конфетти'),
    ChatSticker('crown', '👑', 'Корона'),
    ChatSticker('music', '🎵', 'Музыка'),
  ]),
];

const chatGifs = [
  ChatGif(
    'thumbs-up',
    'Класс 👍',
    'https://media.giphy.com/media/111rboy4Cq9W/giphy.gif',
  ),
  ChatGif(
    'clap',
    'Аплодисменты 👏',
    'https://media.giphy.com/media/7zJzHZdaX5Wc0/giphy.gif',
  ),
  ChatGif(
    'yes',
    'Да ✅',
    'https://media.giphy.com/media/l3q2K5jinAlChoCLS/giphy.gif',
  ),
  ChatGif(
    'no',
    'Нет ❌',
    'https://media.giphy.com/media/l0MYt5jPR6QX5pnqM/giphy.gif',
  ),
  ChatGif(
    'hello',
    'Привет 👋',
    'https://media.giphy.com/media/3o7abKhOpu0NwenH3O/giphy.gif',
  ),
  ChatGif(
    'thanks',
    'Спасибо 🙏',
    'https://media.giphy.com/media/3o7TKSjRrfIPjeiVy/giphy.gif',
  ),
  ChatGif(
    'thinking',
    'Думаю 🤔',
    'https://media.giphy.com/media/3o7WTL3f8YxP0R5CRG/giphy.gif',
  ),
  ChatGif(
    'celebrate',
    'Ура 🎉',
    'https://media.giphy.com/media/5GoVLqeaoN6Pm/giphy.gif',
  ),
];

const chatEmojiKeywords = {
  '👍': 'лайк плюс да класс ок',
  '👎': 'минус нет дизлайк',
  '❤️': 'любовь сердце',
  '🔥': 'огонь круто горячо',
  '😂': 'смех ржу',
  '🥹': 'трогательно слёзы радость',
  '🎉': 'праздник ура конфетти',
  '👏': 'аплодисменты браво',
  '🙏': 'спасибо пожалуйста молитва',
  '✅': 'готово да галочка',
  '❌': 'нет отмена крестик',
  '💯': 'сто процентов идеально',
  '🫶': 'любовь сердце руки',
  '✨': 'блеск искры магия',
  '😊': 'улыбка радость',
  '💪': 'сила мышцы давай',
  '🫠': 'таю плавлюсь устал',
  '💀': 'смерть скелет ржака',
  '🥲': 'улыбка слеза',
  '🤩': 'звёзды восторг',
  '😮‍💨': 'выдох облегчение',
  '🫡': 'салют принято',
  '🤌': 'итальянский жест щепотка',
  '🫰': 'деньги сердечко',
  '☕': 'кофе чай перерыв',
  '💼': 'работа офис дело',
  '⚖️': 'право юрист суд',
  '🚀': 'старт запуск рост',
  '👋': 'привет пока',
};

const _stickerPrefix = 'kd:sticker:';
const _gifPrefix = 'kd:gif:';

String stickerBody(String id) => '$_stickerPrefix$id';

String gifBody(String url) => '$_gifPrefix$url';

ChatSticker? stickerById(String id) {
  for (final pack in chatStickerPacks) {
    for (final sticker in pack.stickers) {
      if (sticker.id == id) return sticker;
    }
  }
  return null;
}

String? stickerGlyphOf(String body) {
  final text = body.trim();
  if (!text.startsWith(_stickerPrefix)) return null;
  return stickerById(text.substring(_stickerPrefix.length))?.glyph ?? '⭐';
}

String? gifUrlOf(String body) {
  final text = body.trim();
  if (!text.startsWith(_gifPrefix)) return null;
  final url = text.substring(_gifPrefix.length);
  final uri = Uri.tryParse(url);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
      ? url
      : null;
}

bool isGifBody(String body) => body.trim().startsWith(_gifPrefix);
