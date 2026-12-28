const _hiddenLogins = {'admin', 'info'};
const _hiddenName = 'главный администратор';

bool isHiddenSystemUser({String? email, String? name}) {
  final login = (email ?? '').trim().toLowerCase().split('@').first;
  if (_hiddenLogins.contains(login)) return true;
  return (name ?? '')
          .trim()
          .toLowerCase()
          .replaceAll('ё', 'е')
          .replaceAll(RegExp(r'\s+'), ' ') ==
      _hiddenName;
}
