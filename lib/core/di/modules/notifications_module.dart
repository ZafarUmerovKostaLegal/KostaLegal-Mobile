import 'package:get_it/get_it.dart';

import '../../../features/notifications/data/notifications_live_client.dart';
import '../../../features/notifications/data/notifications_repository_impl.dart';
import '../../../features/notifications/domain/notifications_repository.dart';
import '../../../features/notifications/presentation/bloc/notifications_cubit.dart';
import '../../config/api_config.dart';
import '../../network/session_token_access.dart';

void registerNotifications(GetIt container) {
  container.registerLazySingleton<NotificationsRepository>(
    () => NotificationsRepositoryImpl(
      apiClient: container(),
      preferences: container(),
    ),
  );
  container.registerLazySingleton<NotificationsLive>(
    () => NotificationsLiveClient(
      readAccessToken: container<SessionTokenAccess>().readAccessToken,
      gateway: () => Uri.parse(ApiConfig.gatewayBase),
    ),
  );
  container.registerLazySingleton(
    () => NotificationsCubit(repository: container(), live: container()),
    dispose: (cubit) async {
      await cubit.stop();
      await cubit.close();
    },
  );
}
