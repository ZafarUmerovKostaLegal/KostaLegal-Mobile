import 'package:get_it/get_it.dart';

import '../../../app/kosta_daily_background.dart';

import '../../../features/kosta_daily/data/chat_remote_data_source.dart';
import '../../../features/kosta_daily/data/chat_repository_impl.dart';
import '../../../features/kosta_daily/data/chat_ws_client.dart';
import '../../../features/kosta_daily/domain/repositories/chat_repository.dart';
import '../../../features/kosta_daily/presentation/bloc/kosta_daily_bloc.dart';
import '../../../features/kosta_daily/presentation/chat_background_delivery.dart';
import '../../../features/kosta_daily/presentation/chat_notification_platform.dart';
import '../../../features/kosta_daily/presentation/chat_notification_service.dart';
import '../../../features/kosta_daily/presentation/chat_push_messaging.dart';
import '../../../features/kosta_daily/presentation/chat_unread_controller.dart';
import '../../../features/kosta_daily/presentation/settings/chat_settings_cubit.dart';
import '../../../features/kosta_daily/presentation/settings/chat_settings_storage.dart';

Future<void> registerChat(GetIt container) async {
  container.registerLazySingleton<ChatWsClient>(
    () => ChatWsClient(localDataSource: container()),
    dispose: (client) => client.dispose(),
  );
  container.registerLazySingleton<ChatRemoteDataSource>(
    () => ChatRemoteDataSourceImpl(apiClient: container()),
  );
  container.registerLazySingleton<ChatRepository>(
    () => ChatRepositoryImpl(remote: container(), ws: container()),
  );
  container.registerLazySingleton<ChatNotificationService>(() {
    final repository = container<ChatRepository>();
    return ChatNotificationService.withPorts(
      directory: repository,
      realtime: repository,
      platform: FlutterChatNotificationPlatform(),
      push: ApnsChatPushMessaging(),
      devices: repository,
      background: AndroidChatBackgroundDelivery(
        onStart: kostaDailyBackgroundMain,
      ),
    );
  });
  final settings = await ChatSettingsCubit.load(
    storage: const ChatSettingsStorage(),
  );
  container.registerSingleton<ChatSettingsCubit>(
    settings,
    dispose: (c) => c.close(),
  );
  container.registerLazySingleton<ChatUnreadController>(
    () => ChatUnreadController(repository: container(), settings: container()),
    dispose: (c) => c.dispose(),
  );
  container.registerFactory(() => KostaDailyBloc(repository: container()));
}
