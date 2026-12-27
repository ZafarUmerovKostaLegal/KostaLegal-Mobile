import '../../admin/domain/admin_repository.dart';
import '../../contacts/domain/contacts_repository.dart';
import '../domain/repositories/tt_projects_repository.dart';
import '../domain/repositories/tt_settings_repository.dart';

class ProjectsEnv {
  const ProjectsEnv({
    required this.repository,
    required this.admin,
    required this.contacts,
    required this.settings,
    this.now = DateTime.now,
  });

  final TtProjectsRepository repository;
  final AdminRepository admin;
  final ContactsRepository contacts;
  final TtSettingsRepository settings;
  final DateTime Function() now;
}
