import '../../../../core/auth/org_roles.dart';
import '../entities/vacation_models.dart';
import 'vacation_logic.dart';

bool canFileAnyLength(VacationViewer viewer) =>
    canAccessAdminOnlyModules(viewer.role) ||
    isPartnerOrgRole(viewer.role, viewer.position);

bool canFileForAny(VacationViewer viewer) =>
    canFileAnyLength(viewer) || isOfficeManagerRole(viewer.role);

bool canManageSchedule(VacationViewer viewer) =>
    switch (viewer.permissions['vacation_can_manage_schedule']) {
      final bool allowed => allowed,
      _ => canFileForAny(viewer),
    };

bool canFileForStaff(VacationViewer viewer) =>
    canFileForAny(viewer) || canManageSchedule(viewer);

bool isOwnLeave(LeaveRequest request, VacationViewer viewer) =>
    request.employeeUserId == null || request.employeeUserId == viewer.id;

bool isFiledForOther(LeaveRequest request) =>
    request.filedByUserId != null &&
    request.filedByUserId != request.employeeUserId;

bool isLeaveAuthor(LeaveRequest request, VacationViewer viewer) =>
    request.employeeUserId == viewer.id ||
    isFiledForOther(request) &&
        (request.filedByUserId == viewer.id || canManageSchedule(viewer));

bool canWithdrawLeave(LeaveRequest request, VacationViewer viewer) =>
    isLeaveAuthor(request, viewer) && isAwaitingDecision(request);

bool canCancelApprovedLeave(LeaveRequest request, VacationViewer viewer) =>
    isLeaveAuthor(request, viewer) && request.status == LeaveStatus.approved;

bool canDeleteLeave(LeaveRequest request, VacationViewer viewer) =>
    canDecideVacationRequests(viewer) ||
    isLeaveAuthor(request, viewer) &&
        (request.status == LeaveStatus.cancelled ||
            request.status == LeaveStatus.declined);
