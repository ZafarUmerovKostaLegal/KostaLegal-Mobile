import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/auth/account_access.dart';
import '../domain/firm_postcard.dart';

class PostcardCubit extends Cubit<FirmPostcard?> {
  PostcardCubit(this._seen, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(null);

  final PostcardSeenRepository _seen;
  final DateTime Function() _now;
  String? _email;

  void check([String? email]) {
    final current = (email ?? _email ?? '').trim();
    if (current.isEmpty || isMeetingRoomAccount(current)) return reset();
    _email = current;
    final card = firmPostcardFor(_now());
    emit(card == null || _seen.seenYear(current) == card.year ? null : card);
  }

  Future<void> dismiss() async {
    final card = state;
    final email = _email;
    emit(null);
    if (card != null && email != null) await _seen.markSeen(email, card.year);
  }

  void reset() {
    _email = null;
    emit(null);
  }
}
