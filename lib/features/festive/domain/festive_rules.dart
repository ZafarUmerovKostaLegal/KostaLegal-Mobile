const _alwaysFestive = {'zumerov'};

String _login(String? email) =>
    (email ?? '').trim().toLowerCase().split('@').first;

bool isFestiveSeason(DateTime now) => switch (now.month) {
  DateTime.december || DateTime.january || DateTime.february => true,
  _ => false,
};

bool isFestiveUser(String? email, DateTime now) {
  final login = _login(email);
  if (login.isEmpty) return false;
  return _alwaysFestive.contains(login) || isFestiveSeason(now);
}

abstract interface class FestivePreference {
  bool get enabled;
  Future<void> setEnabled(bool enabled);
}
