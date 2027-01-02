class TodoScroll {
  const TodoScroll({this.board = 0, this.columns = const {}});

  final double board;
  final Map<int, double> columns;
}

abstract interface class TodoViewMemory {
  int? get boardId;

  void rememberBoard(int boardId);

  TodoScroll scroll(int boardId);

  void rememberScroll(int boardId, TodoScroll scroll);
}
