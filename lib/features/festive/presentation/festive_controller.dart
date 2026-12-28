import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/festive_rules.dart';

class FestiveController extends ChangeNotifier {
  FestiveController(this._preference, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final FestivePreference _preference;
  final DateTime Function() _now;
  String? _email;

  bool get available => isFestiveUser(_email, _now());
  bool get enabled => _preference.enabled;
  bool get visible => available && enabled;

  void bindUser(String? email) {
    if (email == _email) return;
    _email = email;
    notifyListeners();
  }

  void setEnabled(bool value) {
    if (value == enabled) return;
    unawaited(_preference.setEnabled(value));
    notifyListeners();
  }
}
