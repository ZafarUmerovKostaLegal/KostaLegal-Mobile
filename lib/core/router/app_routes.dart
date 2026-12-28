abstract final class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const home = '/home';
  static const tickets = '/tickets';
  static const ticketDetail = '/ticket/:uuid';
  static const attendance = '/attendance';
  static const vacationSchedule = '/vacation-schedule';
  static const inventory = '/inventory';
  static const timeTracking = '/time-tracking';
  static const clientParam = 'client';
  static const timeTrackingNewProject = '/time-tracking/projects/new';
  static const timeTrackingReportPreview = '/time-tracking/reports/preview';
  static const timeTrackingInvoices = '/time-tracking/invoices';
  static const timeTrackingNewInvoice = '/time-tracking/invoices/new';
  static const timeTrackingCombinedInvoice = '/time-tracking/invoices/combined';
  static const projectDetail = '/time-tracking/project/:id';
  static const todo = '/todo';
  static const admin = '/admin';
  static const userEdit = '/admin/user/:id';
  static const expenses = '/expenses';
  static const expensesRequests = '/expenses/requests';
  static const expensesReport = '/expenses/report';
  static const expensesPartnersReport = '/expenses/report?scope=partner';
  static const expensesPartners = '/expenses/partners';
  static const expensesCorporateCard = '/expenses/corporate-card';
  static const expensesCash = '/expenses/cash';
  static const expenseDetail = '/expenses/:id';
  static const rules = '/rules';
  static const help = '/help';
  static const outlookPair = '/outlook-pair';
  static const callSchedule = '/call-schedule';
  static const correspondence = '/correspondence';
  static const accounting = '/accounting';
  static const accountingInvoices = '/accounting/invoices';
  static const accountingCard = '/accounting/card';
  static const accountingReport = '/accounting/report';
  static const kostaDaily = '/kosta-daily';
  static const contacts = '/contacts';
  static const legalHub = '/legal-hub';
  static const fileManager = '/files';
  static const hr = '/hr';
  static const internalCommunication = '/internal-communication';
  static const faq = '/faq';
  static const itSecurity = '/it-security';

  static const timeTrackingReviews = '$timeTracking?view=reviews';
  static const expensesPayouts = '$expenses?focus=pay';
  static const todoInvites = '$todo?invites=1';

  static String correspondenceAttention({bool outgoing = false}) =>
      '$correspondence?view=attention&direction='
      '${outgoing ? 'outgoing' : 'incoming'}';

  static String vacationTab(String tab) => '$vacationSchedule?tab=$tab';

  static String ticketDetailPath(String uuid) => '/ticket/$uuid';
  static String inventoryTag(String code) =>
      '$inventory/tag/${Uri.encodeComponent(code)}';
  static String userEditPath(int id) => '/admin/user/$id';
  static String newProjectPath({String? clientId}) => clientId == null
      ? timeTrackingNewProject
      : '$timeTrackingNewProject?${_clientQuery(clientId)}';

  static String projectDetailPath(String projectId, {String? clientId}) =>
      '/time-tracking/project/${Uri.encodeComponent(projectId)}'
      '${clientId == null ? '' : '?${_clientQuery(clientId)}'}';
  static String projectDuplicatesPath(
    String projectId, {
    required String clientId,
    required String from,
    required String to,
  }) =>
      '/time-tracking/project/${Uri.encodeComponent(projectId)}/duplicates'
      '?${_clientQuery(clientId)}&from=$from&to=$to';
  static String newInvoicePath({
    required String projectId,
    required String from,
    required String to,
  }) =>
      '$timeTrackingNewInvoice?project=${Uri.encodeQueryComponent(projectId)}'
      '&from=$from&to=$to';
  static String _clientQuery(String id) =>
      '$clientParam=${Uri.encodeQueryComponent(id)}';
  static String timeTrackingInvoicePath(String id) =>
      '$timeTrackingInvoices/${Uri.encodeComponent(id)}';
  static String expenseDetailPath(String id) =>
      '/expenses/${Uri.encodeComponent(id)}';
  static bool isFullScreen(String location) => [
    kostaDaily,
    todo,
  ].any((r) => location == r || location.startsWith('$r/'));

  static String kostaDailyRoomPath(int roomId) => '$kostaDaily/chats/$roomId';

  static String withCreate(String path) => '$path?create=1';

  static bool wantsCreate(Uri uri) => uri.queryParameters['create'] == '1';
}
