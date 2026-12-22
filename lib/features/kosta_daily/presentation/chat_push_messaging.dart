import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract interface class ChatPushMessaging {
  Future<String?> initialize(void Function(int roomId) onOpenRoom);

  Future<int?> takeLaunchRoomId();

  Future<String?> token();
  Stream<String> get tokenRefreshes;

  Future<void> deleteToken();
}

class ApnsChatPushMessaging implements ChatPushMessaging {
  ApnsChatPushMessaging({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('kosta_daily/apns');

  final MethodChannel _channel;
  final _tokens = StreamController<String>.broadcast();
  Future<String?>? _initializing;

  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<String?> initialize(void Function(int roomId) onOpenRoom) =>
      _initializing ??= _initialize(onOpenRoom);

  Future<String?> _initialize(void Function(int roomId) onOpenRoom) async {
    if (!_isIOS) return null;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'openRoom':
          final roomId = int.tryParse('${call.arguments}');
          if (roomId != null) onOpenRoom(roomId);
        case 'token':
          final token = '${call.arguments ?? ''}';
          if (token.isNotEmpty) _tokens.add(token);
      }
    });
    try {
      await _channel.invokeMethod<void>('register');
    } on MissingPluginException {
      return null;
    }
    return kReleaseMode ? 'ios' : 'ios-sandbox';
  }

  @override
  Future<int?> takeLaunchRoomId() async {
    final raw = await _channel.invokeMethod<Object?>('launchRoomId');
    return raw == null ? null : int.tryParse('$raw');
  }

  @override
  Future<String?> token() => _channel
      .invokeMethod<String>('token')
      .timeout(const Duration(seconds: 20), onTimeout: () => null);

  @override
  Stream<String> get tokenRefreshes => _tokens.stream;

  @override
  Future<void> deleteToken() => _channel.invokeMethod<void>('unregister');
}
