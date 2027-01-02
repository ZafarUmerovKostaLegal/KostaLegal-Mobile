import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/todo/data/todo_view_memory_impl.dart';
import 'package:kosta_legal/features/todo/domain/todo_view_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('each user keeps an own board and scroll', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    TodoViewMemoryImpl(prefs, userId: 1)
      ..rememberBoard(5)
      ..rememberScroll(
        5,
        const TodoScroll(board: 320.5, columns: {10: 80, 11: 0}),
      );

    final again = TodoViewMemoryImpl(prefs, userId: 1);
    expect(again.boardId, 5);
    expect(again.scroll(5).board, 320.5);
    expect(again.scroll(5).columns, {10: 80});
    expect(again.scroll(6).board, 0);

    final other = TodoViewMemoryImpl(prefs, userId: 2);
    expect(other.boardId, isNull);
    expect(other.scroll(5).board, 0);
  });

  test('damaged data opens the board from the start', () async {
    SharedPreferences.setMockInitialValues({'todo.1.scroll.5': '{"x":'});
    final prefs = await SharedPreferences.getInstance();
    expect(TodoViewMemoryImpl(prefs, userId: 1).scroll(5).board, 0);
  });
}
