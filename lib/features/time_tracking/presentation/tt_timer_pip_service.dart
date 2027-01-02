import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:simple_pip_mode/actions/pip_actions_layout.dart';
import 'package:simple_pip_mode/simple_pip.dart';

import 'tt_global_timer_controller.dart';

class TtTimerPipService extends ChangeNotifier with WidgetsBindingObserver {
  TtTimerPipService(this._timer);

  final TtGlobalTimerController _timer;

  SimplePip? _pip;
  bool _ready = false;
  bool _supported = false;
  bool _autoPipAvailable = false;
  bool _autoPipEnabled = false;
  bool _pipActive = false;
  bool _backgrounded = false;
  bool _disabled = false;
  int _failCount = 0;
  bool _syncing = false;

  bool get isSupported => _supported && !_disabled;

  bool get isActive => _timer.isActive && (_pipActive || _backgrounded);

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _shouldAutoEnter => _timer.isActive && !_disabled && _ready;

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    _timer.addListener(_onTimerChanged);
    if (!_isAndroid) {
      _supported = false;
      return;
    }
    try {
      _supported = await SimplePip.isPipAvailable;
      if (!_supported) return;
      _autoPipAvailable = await SimplePip.isAutoPipAvailable;
      _pip = SimplePip(
        onPipEntered: () => _setPipFlag(true),
        onPipExited: () => _setPipFlag(false),
      );
      await _pip!.setPipActionsLayout(PipActionsLayout.none);
      _ready = true;
      await _syncAutoPip();
    } catch (error, stack) {
      debugPrint('PiP setup failed: $error\n$stack');
      _supported = false;
      _ready = false;
      _disabled = true;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer.removeListener(_onTimerChanged);
    final pip = _pip;
    _pip = null;
    if (pip != null && _autoPipEnabled) {
      unawaited(pip.setAutoPipMode(autoEnter: false).catchError((_) => false));
    }
    _pipActive = false;
    _backgrounded = false;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
        if (!_autoPipAvailable && _shouldAutoEnter && !_pipActive) {
          unawaited(_enterPipLegacy());
        }
        unawaited(_refreshPipFlag());
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        if (!isSupported) return;
        _setBackgrounded(true);
        unawaited(_refreshPipFlag());
      case AppLifecycleState.resumed:
        _unlockAfterFullscreen();
      case AppLifecycleState.detached:
        break;
    }
  }

  void _onTimerChanged() {
    if (_disabled || !_ready) return;
    unawaited(_syncAutoPip());
    notifyListeners();
  }

  void _setBackgrounded(bool value) {
    if (_backgrounded == value) return;
    _backgrounded = value;
    notifyListeners();
  }

  void _setPipFlag(bool value) {
    if (_pipActive == value) return;
    _pipActive = value;
    notifyListeners();
  }

  void _unlockAfterFullscreen() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _setBackgrounded(false);
        _setPipFlag(false);
        unawaited(_refreshPipFlag());
      });
    });
  }

  Future<void> _refreshPipFlag() async {
    if (!_supported || _disabled) return;
    try {
      final active = await SimplePip.isPipActivated;
      if (!active) {
        _setPipFlag(false);
      } else if (_backgrounded) {
        _setPipFlag(true);
      }
    } catch (_) {}
  }

  Future<void> _syncAutoPip() async {
    final pip = _pip;
    if (!_autoPipAvailable || pip == null || _syncing || _disabled) return;
    final want = _shouldAutoEnter;
    if (want == _autoPipEnabled) return;
    _syncing = true;
    try {
      final ok = await pip.setAutoPipMode(
        aspectRatio: (4, 3),
        autoEnter: want,
        seamlessResize: true,
      );
      if (ok) {
        _autoPipEnabled = want;
        _failCount = 0;
      } else {
        _registerFailure();
      }
    } catch (error, stack) {
      debugPrint('PiP auto mode failed: $error\n$stack');
      _registerFailure();
    } finally {
      _syncing = false;
    }
  }

  Future<void> _enterPipLegacy() async {
    final pip = _pip;
    if (pip == null || _pipActive || _disabled) return;
    try {
      final started = await pip.enterPipMode(aspectRatio: (4, 3));
      if (started) {
        _failCount = 0;
        _setPipFlag(true);
      } else {
        _registerFailure();
      }
    } catch (error, stack) {
      debugPrint('PiP legacy enter skipped: $error\n$stack');
    }
  }

  void _registerFailure() {
    _failCount += 1;
    if (_failCount >= 3) {
      _disabled = true;
      debugPrint('PiP disabled after repeated failures');
    }
  }
}
