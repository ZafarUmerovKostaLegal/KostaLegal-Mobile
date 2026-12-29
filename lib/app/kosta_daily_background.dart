import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_background_service_platform_interface/flutter_background_service_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/env_loader.dart';
import '../core/network/api_client.dart';
import '../features/auth/data/datasources/auth_local_data_source.dart';
import '../features/kosta_daily/data/chat_remote_data_source.dart';
import '../features/kosta_daily/data/chat_repository_impl.dart';
import '../features/kosta_daily/data/chat_ws_client.dart';
import '../features/kosta_daily/presentation/chat_background_delivery.dart';
import '../features/kosta_daily/presentation/chat_notification_platform.dart';
import '../features/kosta_daily/presentation/chat_notification_service.dart';

@pragma('vm:entry-point')
Future<void> kostaDailyBackgroundMain(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final userId = prefs.getInt(ChatBackgroundProtocol.userIdKey);
  if (userId == null) {
    await service.stopSelf();
    return;
  }

  var appOnScreen = false;
  service.on(ChatBackgroundProtocol.foreground).listen((event) {
    appOnScreen = event?['value'] == true;
  });

  try {
    await loadEnv();
  } catch (_) {}

  final tokens = AuthLocalDataSourceImpl();
  final api = ApiClient(sessionTokens: tokens);
  final socket = ChatWsClient(localDataSource: tokens);
  final repository = ChatRepositoryImpl(
    remote: ChatRemoteDataSourceImpl(apiClient: api),
    ws: socket,
  );
  final notifications = ChatNotificationService.background(
    directory: repository,
    realtime: repository,
    platform: FlutterChatNotificationPlatform(),
    shouldShow: () => !appOnScreen,
  );

  service.on(ChatBackgroundProtocol.stop).listen((_) async {
    await notifications.stop();
    await socket.dispose();
    api.close();
    await service.stopSelf();
  });

  service.invoke(ChatBackgroundProtocol.hello);
  await notifications.start(userId);
}
