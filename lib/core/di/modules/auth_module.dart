import 'package:get_it/get_it.dart';

import '../../../features/auth/data/datasources/auth_local_data_source.dart';
import '../../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../../features/auth/data/datasources/microsoft_authorization.dart';
import '../../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../../features/auth/domain/repositories/auth_repository.dart';
import '../../../features/auth/domain/usecases/check_auth_status.dart';
import '../../../features/auth/domain/usecases/login_with_microsoft.dart';
import '../../../features/auth/domain/usecases/logout.dart';
import '../../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../network/api_client.dart';
import '../../network/session_token_access.dart';

void registerAuth(GetIt container) {
  container.registerLazySingleton<AuthLocalDataSource>(
    AuthLocalDataSourceImpl.new,
  );
  container.registerLazySingleton<SessionTokenAccess>(
    () => container<AuthLocalDataSource>(),
  );
  container.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(apiClient: container()),
  );
  container.registerLazySingleton<MicrosoftAuthorization>(
    NativeMicrosoftAuthorization.new,
  );
  container.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      authorization: container(),
      remote: container(),
      local: container(),
    ),
  );
  container.registerLazySingleton(() => LoginWithMicrosoft(container()));
  container.registerLazySingleton(() => CheckAuthStatus(container()));
  container.registerLazySingleton(() => Logout(container()));
  container.registerFactory(
    () => AuthBloc(
      loginWithMicrosoft: container(),
      checkAuthStatus: container(),
      logout: container(),
      sessionExpired: container<ApiClient>().sessionExpired,
    ),
  );
}
