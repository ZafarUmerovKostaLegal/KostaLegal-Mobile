import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/tickets/domain/entities/ticket.dart';
import 'package:kosta_legal/features/tickets/domain/repositories/tickets_repository.dart';
import 'package:kosta_legal/features/tickets/domain/use_cases/ticket_workflows.dart';

class _Repository implements TicketsRepository {
  @override
  Future<Ticket> getTicket(String uuid) async =>
      throw const ServerException('Заявка не найдена', 404);

  @override
  Future<List<TicketComment>> getComments(String uuid) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a missing ticket is reported with the server text', () async {
    await expectLater(
      TicketQueries(_Repository()).details('u'),
      throwsA(
        isA<ServerException>().having((e) => '$e', 'text', 'Заявка не найдена'),
      ),
    );
  });
}
