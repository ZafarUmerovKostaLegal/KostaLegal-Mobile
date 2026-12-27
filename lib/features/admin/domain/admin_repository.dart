import 'dart:typed_data';

import '../../time_tracking/domain/entities/time_entry.dart';
import 'admin_models.dart';

abstract class AdminRepository {
  Future<AdminUsersPage> users(
    AdminUsersFilter filter, {
    required int skip,
    required int limit,
  });
  Future<List<String>> positions();
  Future<void> setRole(int userId, String role);
  Future<void> setTimeTrackingRole(int userId, TimeTrackingRole role);
  Future<void> setPosition(int userId, String? position);
  Future<void> setBlocked(int userId, bool blocked);
  Future<void> setArchived(int userId, bool archived);

  Future<AdminUser> user(int userId);
  Future<AdminUser> setInitials(int userId, String initials);
  Future<void> setManualArchived(AdminUser user, bool archived);
  Future<void> syncUser(AdminUser user, {double? weeklyCapacity});

  Future<List<UserRate>> billableRates(int userId);
  Future<List<UserRate>?> costRates(int userId);
  Future<void> createRate(int userId, RateDraft draft);
  Future<void> updateRate(int userId, String rateId, RateDraft draft);
  Future<void> setRateEnd(int userId, String rateId, String? to);
  Future<String?> changeRateFrom(
    int userId,
    RateDraft draft, {
    required String? sourceRateId,
  });
  Future<void> deleteRate(int userId, String rateId);

  Future<List<AdminProject>> projects();
  Future<List<AdminPartner>> partners();
  Future<List<String>> projectAccess(int userId);
  Future<void> setProjectAccess(int userId, List<String> projectIds);
  Future<bool> canTransferWithoutAccess(int userId);
  Future<void> setTransferWithoutAccess(int userId, bool enabled);
  Future<Map<String, double>> projectHours(int userId, String from, String to);
  Future<List<TimeEntry>> projectEntries(
    int userId,
    String projectId,
    String from,
    String to,
  );

  Future<Uint8List> photo(String url);
}
