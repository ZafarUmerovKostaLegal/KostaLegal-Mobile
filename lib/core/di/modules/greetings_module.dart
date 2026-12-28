import 'package:get_it/get_it.dart';

import '../../../features/festive/data/festive_preference_store.dart';
import '../../../features/festive/domain/festive_rules.dart';
import '../../../features/festive/presentation/festive_controller.dart';
import '../../../features/home/data/hub_badges_repository_impl.dart';
import '../../../features/home/domain/hub_badges.dart';
import '../../../features/home/presentation/hub_badges_cubit.dart';
import '../../../features/notifications/domain/notifications_repository.dart';
import '../../../features/outlook_pair/data/outlook_pair_repository_impl.dart';
import '../../../features/outlook_pair/domain/outlook_pair.dart';
import '../../../features/postcard/data/postcard_seen_store.dart';
import '../../../features/postcard/domain/firm_postcard.dart';
import '../../../features/postcard/presentation/postcard_cubit.dart';
import '../../../features/secret_santa/data/santa_repository_impl.dart';
import '../../../features/secret_santa/domain/santa_models.dart';

void registerGreetings(GetIt container) {
  container.registerLazySingleton<HubBadgesRepository>(
    () => HubBadgesRepositoryImpl(
      reports: container(),
      expenses: container(),
      letters: container(),
      leaves: container(),
      boards: container(),
    ),
  );
  container.registerLazySingleton(
    () => HubBadgesCubit(
      container(),
      changes: container<NotificationsLive>().received,
    ),
    dispose: (cubit) => cubit.close(),
  );
  container.registerLazySingleton<FestivePreference>(
    () => FestivePreferenceStore(container()),
  );
  container.registerLazySingleton(
    () => FestiveController(container()),
    dispose: (controller) => controller.dispose(),
  );
  container.registerLazySingleton<PostcardSeenRepository>(
    () => PostcardSeenStore(container()),
  );
  container.registerLazySingleton(
    () => PostcardCubit(container()),
    dispose: (cubit) => cubit.close(),
  );
  container.registerLazySingleton<OutlookPairRepository>(
    () => OutlookPairRepositoryImpl(container()),
  );
  container.registerLazySingleton<SantaRepository>(
    () => SantaRepositoryImpl(
      apiClient: container(),
      contacts: container(),
      timeTracking: container(),
      prefs: container(),
    ),
  );
}
