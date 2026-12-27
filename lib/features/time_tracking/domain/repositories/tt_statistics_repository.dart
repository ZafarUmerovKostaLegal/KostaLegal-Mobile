import '../entities/tt_statistics.dart';

abstract class TtStatisticsRepository {
  Future<({List<StatsSubject> teams, List<StatsSubject> people})> subjects();

  Future<StatsReport> report({
    required StatsKind kind,
    required String subjectId,
    required String from,
    required String to,
    int page = 1,
  });
}
