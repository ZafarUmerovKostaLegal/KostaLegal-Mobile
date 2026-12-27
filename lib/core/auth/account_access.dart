import 'org_roles.dart';

const _meetingRoomEmails = {
  'smallmeetingroom@kostalegal.com',
  'largemeetingroom@kostalegal.com',
};

const _scheduleOnlyEmail = 'znurmatov@kostalegal.com';

const _itSecurityLogins = {'aakhmadjonov', 'zumerov'};

String _normalizeEmail(String? email) => (email ?? '').trim().toLowerCase();

String _emailLogin(String? email) => _normalizeEmail(email).split('@').first;

bool isMeetingRoomAccount(String? email) =>
    _meetingRoomEmails.contains(_normalizeEmail(email));

bool isScheduleOnlyAccount(String? email) =>
    _normalizeEmail(email) == _scheduleOnlyEmail;

bool isRestrictedAccount(String? email) =>
    isMeetingRoomAccount(email) || isScheduleOnlyAccount(email);

bool canAccessItSecurity(String? email) =>
    _itSecurityLogins.contains(_emailLogin(email));

bool canAccessLegalHub(String? email, {String? role, String? position}) {
  if (isMeetingRoomAccount(email)) return false;
  if (isOfficeManagerRole(role) && !hasPartnerAccess(role, position)) {
    return false;
  }
  return _emailLogin(email).isNotEmpty;
}
