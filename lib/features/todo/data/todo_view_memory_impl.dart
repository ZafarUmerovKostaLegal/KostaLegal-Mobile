import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/todo_view_memory.dart';

class TodoViewMemoryImpl implements TodoViewMemory {
  TodoViewMemoryImpl(this._prefs, {required int userId})
    : _boardKey = 'todo.$userId.board',
      _scrollPrefix = 'todo.$userId.scroll.';

  final SharedPreferences _prefs;
  final String _boardKey;
  final String _scrollPrefix;

  @override
  int? get boardId => _prefs.getInt(_boardKey);

  @override
  void rememberBoard(int boardId) =>
      unawaited(_prefs.setInt(_boardKey, boardId));

  @override
  TodoScroll scroll(int boardId) {
    try {
      final raw = _prefs.getString('$_scrollPrefix$boardId');
      if (raw == null) return const TodoScroll();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return TodoScroll(
        board: (json['x'] as num).toDouble(),
        columns: {
          for (final MapEntry(:key, :value)
              in (json['y'] as Map<String, dynamic>).entries)
            int.parse(key): (value as num).toDouble(),
        },
      );
    } catch (_) {
      return const TodoScroll();
    }
  }

  @override
  void rememberScroll(int boardId, TodoScroll scroll) => unawaited(
    _prefs.setString(
      '$_scrollPrefix$boardId',
      jsonEncode({
        'x': scroll.board,
        'y': {
          for (final MapEntry(:key, :value) in scroll.columns.entries)
            if (value > 0) '$key': value,
        },
      }),
    ),
  );
}
