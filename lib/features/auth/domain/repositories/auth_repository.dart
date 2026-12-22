import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/user.dart';

abstract class AuthRepository {
  Future<Either<Failure, User>> loginWithMicrosoft();

  Future<Either<Failure, User>> checkAuthStatus();

  Future<Either<Failure, void>> logout();
}
