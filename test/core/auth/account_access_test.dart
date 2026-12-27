import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/auth/account_access.dart';

void main() {
  test('recognizes restricted accounts regardless of case and spacing', () {
    expect(isMeetingRoomAccount(' SmallMeetingRoom@kostalegal.com '), isTrue);
    expect(isMeetingRoomAccount('largemeetingroom@kostalegal.com'), isTrue);
    expect(isScheduleOnlyAccount('ZNurmatov@kostalegal.com'), isTrue);
    expect(isRestrictedAccount('znurmatov@kostalegal.com'), isTrue);
    expect(isRestrictedAccount('smallmeetingroom@kostalegal.com'), isTrue);
    expect(isRestrictedAccount('user@example.test'), isFalse);
    expect(isRestrictedAccount(null), isFalse);
  });

  test('IT security is limited to exact logins', () {
    expect(canAccessItSecurity('AAkhmadjonov@kostalegal.com'), isTrue);
    expect(canAccessItSecurity('zumerov'), isTrue);
    expect(canAccessItSecurity('zumerov2@kostalegal.com'), isFalse);
    expect(canAccessItSecurity(''), isFalse);
    expect(canAccessItSecurity(null), isFalse);
  });

  test('Legal Hub needs a personal account', () {
    expect(canAccessLegalHub('user@example.test'), isTrue);
    expect(canAccessLegalHub('smallmeetingroom@kostalegal.com'), isFalse);
    expect(canAccessLegalHub(' '), isFalse);
    bool office([String? position]) => canAccessLegalHub(
      'user@example.test',
      role: 'Офис менеджер',
      position: position,
    );
    expect(office(), isFalse);
    expect(office('Partner'), isTrue);
    expect(canAccessLegalHub(null), isFalse);
  });
}
