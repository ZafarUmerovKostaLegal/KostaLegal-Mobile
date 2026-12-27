import 'security_logic.dart';
import 'security_models.dart';

abstract class SecurityRepository {
  Future<List<GuardEvent>> events();
  Future<SecurityFile> file(String eventId, String name);

  Future<List<GuardLimit>> limits();
  Future<void> saveLimit(GuardLimit limit);

  Future<GuardStorage> storage();
  Future<void> deleteFiles(List<String> ids);
}

abstract class SecurityReports {
  Future<SecurityFile> pdf(SecurityReport report);
}

abstract class SecurityUserStore {
  String? read();
  Future<void> write(String? userId);
}
