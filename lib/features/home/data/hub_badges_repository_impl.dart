import '../../../core/auth/org_roles.dart';
import '../../auth/domain/entities/user.dart';
import '../../correspondence/domain/corr_logic.dart';
import '../../correspondence/domain/corr_models.dart';
import '../../correspondence/domain/corr_repository.dart';
import '../../expenses/domain/entities/expense.dart';
import '../../expenses/domain/entities/expense_sections.dart';
import '../../expenses/domain/expense_permissions.dart';
import '../../expenses/domain/repositories/expenses_repository.dart';
import '../../time_tracking/domain/repositories/tt_admin_repositories.dart';
import '../../time_tracking/domain/tt_access.dart';
import '../../todo/domain/todo_repository.dart';
import '../../vacation/domain/repositories/vacation_repository.dart';
import '../domain/hub_badges.dart';

class HubBadgesRepositoryImpl implements HubBadgesRepository {
  const HubBadgesRepositoryImpl({
    required this.reports,
    required this.expenses,
    required this.letters,
    required this.leaves,
    required this.boards,
  });

  final TtReportsRepository reports;
  final ExpensesRepository expenses;
  final CorrRepository letters;
  final VacationRepository leaves;
  final TodoRepository boards;

  static bool _confirms(User user) =>
      isExpensePaymentConfirmer(user.email, displayName: user.displayName);

  @override
  Set<HubBadgeKind> kindsFor(User user) => {
    if (canViewTimeTrackingReports(user) &&
        hasPartnerAccess(user.role, user.position))
      HubBadgeKind.timeTracking,
    if (_confirms(user) || ExpenseAccess.canModerate(user.role, user.position))
      HubBadgeKind.expenses,
    if (hasCorrAttention(user)) HubBadgeKind.correspondence,
    HubBadgeKind.vacation,
    HubBadgeKind.todo,
  };

  @override
  Future<HubBadge> load(HubBadgeKind kind, User user) => switch (kind) {
    HubBadgeKind.timeTracking => _reviews(),
    HubBadgeKind.expenses => _expenses(user),
    HubBadgeKind.correspondence => _letters(user),
    HubBadgeKind.vacation => _leaves(),
    HubBadgeKind.todo => _invites(),
  };

  Future<HubBadge> _reviews() async =>
      reviewsBadge((await reports.listPending()).length);

  Future<int> _expenseTotal(String status) async {
    final page = await expenses.listPage(
      const ExpenseFilters().query(
        ExpenseSection.company,
        status: status,
        limit: 1,
      ),
    );
    return page.fold((failure) => throw failure, (page) => page.total);
  }

  Future<HubBadge> _expenses(User user) async {
    final confirmer = _confirms(user);
    final (payouts, approvals) = await (
      confirmer
          ? _expenseTotal(awaitingReimbursementStatus)
          : Future<int>.value(0),
      _expenseTotal(ExpenseStatus.pendingApproval.apiValue),
    ).wait;
    return expensesBadge(
      confirmer: confirmer,
      payouts: payouts,
      approvals: approvals,
    );
  }

  Future<int> _letterTotal(CorrDirection direction, User user) async {
    final query = corrQuery(
      direction: direction,
      tab: CorrTab.attention,
      skip: 0,
      userId: user.id,
    );
    return (await letters.list({...query, 'limit': '1'})).total;
  }

  Future<HubBadge> _letters(User user) async {
    try {
      final (outgoing, incoming) = await (
        _letterTotal(CorrDirection.outgoing, user),
        _letterTotal(CorrDirection.incoming, user),
      ).wait;
      return lettersBadge(outgoing: outgoing, incoming: incoming);
    } catch (_) {
      final stats = await letters.stats();
      return lettersBadge(
        outgoing: stats.outgoingPending,
        incoming: stats.incomingNew,
      );
    }
  }

  Future<HubBadge> _leaves() async {
    final badge = await leaves.fetchBadge();
    return leavesBadge(toDecide: badge.toDecide, mine: badge.minePending);
  }

  Future<HubBadge> _invites() async => invitesBadge(
    (await boards.invites()).where((i) => i.status == 'pending').length,
  );
}
