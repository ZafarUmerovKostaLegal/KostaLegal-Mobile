import 'package:equatable/equatable.dart';

class ChatPollOption extends Equatable {
  const ChatPollOption({
    required this.index,
    required this.text,
    this.votes = 0,
    this.voterIds = const [],
  });

  final int index;
  final String text;
  final int votes;
  final List<int> voterIds;

  ChatPollOption copyWith({String? text}) => ChatPollOption(
    index: index,
    text: text ?? this.text,
    votes: votes,
    voterIds: voterIds,
  );

  @override
  List<Object?> get props => [index, text, votes, voterIds];
}

class ChatPoll extends Equatable {
  const ChatPoll({
    required this.id,
    required this.question,
    required this.options,
    this.isQuiz = false,
    this.allowsMultiple = false,
    this.isAnonymous = false,
    this.isClosed = false,
    this.correctOptionIndex,
    this.explanation,
    this.totalVoters = 0,
    this.myVotes = const [],
  });

  final int id;
  final bool isQuiz;
  final String question;
  final List<ChatPollOption> options;
  final bool allowsMultiple;
  final bool isAnonymous;
  final bool isClosed;
  final int? correctOptionIndex;
  final String? explanation;
  final int totalVoters;
  final List<int> myVotes;

  bool get voted => myVotes.isNotEmpty;

  bool get showsResults => isClosed || voted || isQuiz;

  int get totalVotes {
    final sum = options.fold(0, (sum, option) => sum + option.votes);
    return sum > 0 ? sum : totalVoters;
  }

  double shareOf(ChatPollOption option) {
    final top = options.fold(1, (best, o) => o.votes > best ? o.votes : best);
    return option.votes / top;
  }

  bool isCorrect(ChatPollOption option) =>
      correctOptionIndex != null && option.index == correctOptionIndex;

  bool isMistake(ChatPollOption option) =>
      correctOptionIndex != null &&
      myVotes.contains(option.index) &&
      option.index != correctOptionIndex;

  ChatPoll reveal({
    required String question,
    List<String> options = const [],
    String? explanation,
  }) => _with(
    question: question,
    options: [
      for (final option in this.options)
        option.index >= 0 && option.index < options.length
            ? option.copyWith(text: options[option.index])
            : option,
    ],
    explanation: correctOptionIndex != null && voted ? explanation : null,
  );

  ChatPoll seenBy(int userId, {ChatPoll? previous}) {
    final mine = isAnonymous
        ? (previous?.myVotes ?? const <int>[])
        : [
            for (final option in options)
              if (option.voterIds.contains(userId)) option.index,
          ];
    final answered = mine.isNotEmpty;
    return _with(
      myVotes: mine,
      correctOptionIndex: isClosed || answered
          ? correctOptionIndex ?? previous?.correctOptionIndex
          : null,
      explanation: answered ? explanation ?? previous?.explanation : null,
      hideCorrect: !isClosed && !answered,
    );
  }

  ChatPoll _with({
    String? question,
    List<ChatPollOption>? options,
    List<int>? myVotes,
    int? correctOptionIndex,
    bool hideCorrect = false,
    required String? explanation,
  }) => ChatPoll(
    id: id,
    isQuiz: isQuiz,
    question: question ?? this.question,
    options: options ?? this.options,
    allowsMultiple: allowsMultiple,
    isAnonymous: isAnonymous,
    isClosed: isClosed,
    correctOptionIndex: hideCorrect
        ? null
        : correctOptionIndex ?? this.correctOptionIndex,
    explanation: explanation,
    totalVoters: totalVoters,
    myVotes: myVotes ?? this.myVotes,
  );

  @override
  List<Object?> get props => [
    id,
    isQuiz,
    question,
    options,
    allowsMultiple,
    isAnonymous,
    isClosed,
    correctOptionIndex,
    explanation,
    totalVoters,
    myVotes,
  ];
}

class ChatTask extends Equatable {
  const ChatTask({
    required this.id,
    required this.text,
    this.cipher,
    this.completedBy,
  });

  final int id;
  final String text;
  final String? cipher;
  final int? completedBy;

  bool get isDone => completedBy != null;

  ChatTask copyWith({String? text}) => ChatTask(
    id: id,
    text: text ?? this.text,
    cipher: cipher,
    completedBy: completedBy,
  );

  @override
  List<Object?> get props => [id, text, cipher, completedBy];
}

class ChatChecklist extends Equatable {
  const ChatChecklist({
    required this.id,
    required this.title,
    required this.tasks,
    this.othersCanComplete = false,
    this.othersCanAppend = false,
    this.canToggle = false,
    this.canAppend = false,
    this.canRemove = false,
  });

  static const maxTasks = 30;
  static const maxTaskLength = 200;

  final int id;
  final String title;
  final List<ChatTask> tasks;
  final bool othersCanComplete;
  final bool othersCanAppend;
  final bool canToggle;
  final bool canAppend;
  final bool canRemove;

  int get doneCount => tasks.where((task) => task.isDone).length;

  bool get isFull => tasks.length >= maxTasks;

  ChatChecklist reveal({required String title, List<ChatTask>? tasks}) =>
      ChatChecklist(
        id: id,
        title: title,
        tasks: tasks ?? this.tasks,
        othersCanComplete: othersCanComplete,
        othersCanAppend: othersCanAppend,
        canToggle: canToggle,
        canAppend: canAppend,
        canRemove: canRemove,
      );

  ChatChecklist seenBy(int userId, {required int authorId}) {
    final author = userId == authorId;
    return ChatChecklist(
      id: id,
      title: title,
      tasks: tasks,
      othersCanComplete: othersCanComplete,
      othersCanAppend: othersCanAppend,
      canToggle: author || othersCanComplete,
      canAppend: author || othersCanAppend,
      canRemove: author,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    tasks,
    othersCanComplete,
    othersCanAppend,
    canToggle,
    canAppend,
    canRemove,
  ];
}

class NewPoll extends Equatable {
  const NewPoll({
    required this.question,
    required this.options,
    this.isQuiz = false,
    this.allowsMultiple = false,
    this.isAnonymous = false,
    this.correctOptionIndex,
    this.explanation,
  });

  factory NewPoll.compose({
    required bool isQuiz,
    required String question,
    required List<String> options,
    bool allowsMultiple = false,
    bool isAnonymous = false,
    int correctIndex = 0,
    String explanation = '',
  }) {
    final kept = <String>[];
    int? correct;
    for (final (i, option) in options.indexed) {
      final text = option.trim();
      if (text.isEmpty) continue;
      if (i == correctIndex) correct = kept.length;
      kept.add(text);
    }
    final note = explanation.trim();
    return NewPoll(
      question: question.trim(),
      options: kept,
      isQuiz: isQuiz,
      allowsMultiple: !isQuiz && allowsMultiple,
      isAnonymous: isAnonymous,
      correctOptionIndex: isQuiz ? correct : null,
      explanation: isQuiz && note.isNotEmpty ? note : null,
    );
  }

  static const minOptions = 2;
  static const maxOptions = 10;
  static const maxQuestionLength = 500;
  static const maxExplanationLength = 1000;

  final String question;
  final List<String> options;
  final bool isQuiz;
  final bool allowsMultiple;
  final bool isAnonymous;
  final int? correctOptionIndex;
  final String? explanation;

  String? get problem {
    if (question.isEmpty) return 'Введите вопрос';
    if (options.length < minOptions) {
      return 'Нужно минимум 2 варианта ответа';
    }
    if (isQuiz && correctOptionIndex == null) {
      return 'Отметьте правильный ответ';
    }
    return null;
  }

  @override
  List<Object?> get props => [
    question,
    options,
    isQuiz,
    allowsMultiple,
    isAnonymous,
    correctOptionIndex,
    explanation,
  ];
}

class NewChecklist extends Equatable {
  const NewChecklist({
    required this.title,
    required this.tasks,
    this.othersCanComplete = false,
    this.othersCanAppend = false,
  });

  factory NewChecklist.compose({
    required String title,
    required List<String> tasks,
    bool othersCanComplete = false,
    bool othersCanAppend = false,
  }) => NewChecklist(
    title: title.trim(),
    tasks: [
      for (final task in tasks)
        if (task.trim().isNotEmpty) task.trim(),
    ],
    othersCanComplete: othersCanComplete,
    othersCanAppend: othersCanAppend,
  );

  static const maxTitleLength = 255;

  final String title;
  final List<String> tasks;
  final bool othersCanComplete;
  final bool othersCanAppend;

  String? get problem {
    if (title.isEmpty) return 'Введите название';
    if (tasks.isEmpty) return 'Добавьте хотя бы одну задачу';
    return null;
  }

  @override
  List<Object?> get props => [title, tasks, othersCanComplete, othersCanAppend];
}
