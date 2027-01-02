import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_local_data_source.dart';
import '../datasources/auth_remote_data_source.dart';
import '../datasources/microsoft_authorization.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required MicrosoftAuthorization authorization,
    required AuthRemoteDataSource remote,
    required AuthLocalDataSource local,
  }) : _authorization = authorization,
       _remoteDataSource = remote,
       _localDataSource = local;

  final MicrosoftAuthorization _authorization;
  final AuthRemoteDataSource _remoteDataSource;
  final AuthLocalDataSource _localDataSource;

  @override
  Future<Either<Failure, User>> loginWithMicrosoft() async {
    try {
      final authCode = await _authorization.obtainAuthorizationCode();
      final token = await _remoteDataSource.exchangeCode(authCode);
      await _localDataSource.writeAccessToken(token);
      final user = await _remoteDataSource.fetchCurrentUser();
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(
        AuthFailure('Не удалось выполнить вход. Попробуйте ещё раз.'),
      );
    }
  }

  @override
  Future<Either<Failure, User>> checkAuthStatus() async {
    try {
      final token = await _localDataSource.readAccessToken();
      if (token == null || token.isEmpty) {
        return const Left(NotAuthenticatedFailure());
      }

      final user = await _remoteDataSource.fetchCurrentUser();
      return Right(user);
    } on AuthException {
      await _forgetToken();
      return const Left(NotAuthenticatedFailure());
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(NotAuthenticatedFailure());
    }
  }

  @override
  Future<Either<Failure, void>> logout() async {
    final result = await _closeRemoteSession();
    final forgotten = await _forgetToken();
    return forgotten
        ? result
        : const Left(ServerFailure('Не удалось удалить данные входа'));
  }

  Future<Either<Failure, void>> _closeRemoteSession() async {
    try {
      final token = await _localDataSource.readAccessToken();
      if (token != null && token.isNotEmpty) {
        await _remoteDataSource.logoutSession();
      }
      return const Right(null);
    } on AuthException {
      return const Right(null);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  Future<bool> _forgetToken() async {
    try {
      await _localDataSource.deleteAccessToken();
      return true;
    } catch (_) {
      return false;
    }
  }
}
