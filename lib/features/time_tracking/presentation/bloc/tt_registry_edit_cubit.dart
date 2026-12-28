import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../accounting/domain/accounting_repository.dart';
import '../../../accounting/domain/invoice_registry.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/repositories/tt_invoices_repository.dart';

class TtRegistryEditState extends Equatable {
  const TtRegistryEditState({
    this.busy = false,
    this.changes = 0,
    this.message,
    this.messageId = 0,
  });

  final bool busy;
  final int changes;
  final String? message;
  final int messageId;

  @override
  List<Object?> get props => [busy, changes, message, messageId];
}

class TtRegistryEditCubit extends Cubit<TtRegistryEditState> {
  TtRegistryEditCubit({required this.invoices, required this.registry})
    : super(const TtRegistryEditState());

  final TtInvoicesRepository invoices;
  final AccountingRepository registry;

  Future<bool> _run(
    Future<void> Function() action,
    String done, {
    String Function()? result,
  }) async {
    if (state.busy) return false;
    final TtRegistryEditState(:changes, :messageId) = state;
    emit(
      TtRegistryEditState(busy: true, changes: changes, messageId: messageId),
    );
    try {
      await action();
      if (isClosed) return true;
      emit(
        TtRegistryEditState(
          changes: changes + 1,
          message: result?.call() ?? done,
          messageId: messageId + 1,
        ),
      );
      return true;
    } catch (e) {
      if (isClosed) return false;
      emit(
        TtRegistryEditState(
          changes: changes,
          message: userErrorText(e),
          messageId: messageId + 1,
        ),
      );
      return false;
    }
  }

  Future<bool> setStatus(String year, RegistryRow row, String status) => _run(
    () => year == registrySystemYear
        ? invoices.setRegistryStatus(registryInvoiceId(row), status)
        : registry.patchRow(row['id'] ?? '', {'statusNote': status}),
    'Статус изменён',
  );

  Future<bool> pay(RegistryRow row, double delta) => _run(
    () => invoices.pay(
      registryInvoiceId(row),
      TtPaymentInput(amount: delta, note: 'Внесено в реестре инвойсов'),
    ),
    'Оплата записана',
  );

  Future<bool> saveCommission(RegistryRow row, double? amount) => _run(
    () => invoices.saveCommission(registryInvoiceId(row), amount),
    'Комиссия сохранена',
  );

  Future<bool> saveAmount(RegistryRow row, double amount) {
    const done = 'Сумма изменена';
    var stale = false;
    return _run(
      () async {
        final saved = await invoices.saveAmount(registryInvoiceId(row), amount);
        stale = saved.pdfTotal != null;
      },
      done,
      result: () => stale ? '$done. Не забудьте заменить PDF' : done,
    );
  }

  Future<bool> saveNote(
    RegistryRow row,
    String note, {
    required bool internal,
  }) => _run(
    () => invoices.saveNote(registryInvoiceId(row), note, internal: internal),
    'Примечание сохранено',
  );

  Future<bool> saveClientName(List<String> invoiceIds, String name) => _run(
    () => registry.saveClientName(invoiceIds, name),
    'Название изменено, строк: ${invoiceIds.length}',
  );

  Future<bool> createRow(RegistryRow row) =>
      _run(() => registry.createRow(row), 'Строка добавлена');

  Future<bool> patchRow(String id, RegistryRow changes) =>
      _run(() => registry.patchRow(id, changes), 'Строка сохранена');
}
