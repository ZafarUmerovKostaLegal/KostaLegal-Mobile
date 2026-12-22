import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/tt_invoices_repository.dart';
import '../../domain/tt_invoice_logic.dart';

class TtInvoiceDetailState extends Equatable {
  const TtInvoiceDetailState({
    this.invoice,
    this.directory = const TtInvoiceDirectory(),
    this.pdf,
    this.loading = true,
    this.error,
    this.busy = false,
    this.deleted = false,
    this.message,
    this.messageId = 0,
  });

  final TtInvoice? invoice;
  final TtInvoiceDirectory directory;
  final TtInvoicePdf? pdf;
  final bool loading;
  final String? error;
  final bool busy;
  final bool deleted;
  final String? message;
  final int messageId;

  String get clientName =>
      directory.client(invoice?.clientId ?? '')?.name ?? '';

  String get projectName =>
      directory.project(invoice?.projectId ?? '')?.name ?? '';

  TtInvoiceDetailState copyWith({
    TtInvoice? invoice,
    TtInvoiceDirectory? directory,
    TtInvoicePdf? Function()? pdf,
    bool? loading,
    String? Function()? error,
    bool? busy,
    bool? deleted,
    String? message,
  }) => TtInvoiceDetailState(
    invoice: invoice ?? this.invoice,
    directory: directory ?? this.directory,
    pdf: pdf == null ? this.pdf : pdf(),
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    busy: busy ?? this.busy,
    deleted: deleted ?? this.deleted,
    message: message ?? this.message,
    messageId: message == null ? messageId : messageId + 1,
  );

  @override
  List<Object?> get props => [
    invoice,
    directory,
    pdf,
    loading,
    error,
    busy,
    deleted,
    message,
    messageId,
  ];
}

class TtInvoiceDetailCubit extends Cubit<TtInvoiceDetailState> {
  TtInvoiceDetailCubit({required this.id, required this.repository})
    : super(const TtInvoiceDetailState());

  final String id;
  final TtInvoicesRepository repository;

  Future<void> start() => Future.wait([load(), _loadDirectory(), _loadPdf()]);

  Future<void> load() async {
    emit(state.copyWith(loading: state.invoice == null, error: () => null));
    try {
      final invoice = await repository.getInvoice(id);
      if (!isClosed) emit(state.copyWith(invoice: invoice, loading: false));
    } catch (e) {
      if (isClosed) return;
      final text = userErrorText(e);
      emit(
        state.invoice == null
            ? state.copyWith(loading: false, error: () => text)
            : state.copyWith(loading: false, message: text),
      );
    }
  }

  Future<void> refresh() => Future.wait([load(), _loadPdf()]);

  Future<void> _loadDirectory() async {
    try {
      final directory = await repository.loadDirectory();
      if (!isClosed) emit(state.copyWith(directory: directory));
    } catch (_) {}
  }

  Future<void> _loadPdf() async {
    try {
      final pdf = await repository.currentPdf(id);
      if (!isClosed) emit(state.copyWith(pdf: () => pdf));
    } catch (_) {}
  }

  Future<bool> _act(Future<void> Function() action, String done) async {
    if (state.busy) return false;
    emit(state.copyWith(busy: true));
    try {
      await action();
    } catch (e) {
      if (!isClosed)
        emit(state.copyWith(busy: false, message: userErrorText(e)));
      return false;
    }
    if (isClosed) return true;
    TtInvoice? fresh;
    try {
      fresh = await repository.getInvoice(id);
    } catch (_) {}
    if (isClosed) return true;
    emit(
      state.copyWith(
        invoice: fresh,
        busy: false,
        message: fresh == null
            ? '$done. Обновите страницу, чтобы увидеть изменения'
            : done,
      ),
    );
    return true;
  }

  Future<bool> markSent() =>
      _act(() => repository.markSent(id), 'Счёт отмечен отправленным');

  Future<bool> unsend() => _act(
    () => repository.unsend(id),
    'Отметка отправки снята, счёт снова черновик',
  );

  Future<bool> markViewed() =>
      _act(() => repository.markViewed(id), 'Отмечено: оплата в пути');

  Future<bool> cancel() => _act(() => repository.cancel(id), 'Счёт отменён');

  Future<bool> restore() =>
      _act(() => repository.restore(id), 'Счёт восстановлен');

  Future<bool> edit(TtInvoiceEdit edit) =>
      _act(() => repository.edit(id, edit), 'Черновик сохранён');

  Future<bool> savePaymentDocument(String document) => _act(
    () => repository.savePaymentDocument(id, document),
    'Подтверждение оплаты сохранено',
  );

  Future<bool> saveCommission(double? amount) =>
      _act(() => repository.saveCommission(id, amount), 'Комиссия сохранена');

  Future<bool> pay(TtPaymentInput payment) async {
    final before = state.invoice;
    final done = await _act(
      () => repository.pay(id, payment),
      'Оплата записана',
    );
    if (!done || isClosed) return done;
    final after = state.invoice;
    if (after == null || before == null) return done;
    if (after.balance == before.balance && !after.isPaid) {
      emit(
        state.copyWith(
          message: 'Сервер принял запрос, но остаток не изменился',
        ),
      );
    } else if (after.needsPaymentDocument) {
      emit(
        state.copyWith(
          message: 'Оплата записана. Укажите документ, подтверждающий оплату',
        ),
      );
    }
    return done;
  }

  Future<void> delete() async {
    if (state.busy) return;
    emit(state.copyWith(busy: true));
    try {
      await repository.delete(id);
      if (!isClosed) {
        emit(
          state.copyWith(busy: false, deleted: true, message: 'Счёт удалён'),
        );
      }
    } catch (e) {
      if (!isClosed)
        emit(state.copyWith(busy: false, message: userErrorText(e)));
    }
  }

  Future<TtReportFile?> downloadPdf() async {
    final pdf = state.pdf;
    if (pdf == null || state.busy) return null;
    emit(state.copyWith(busy: true));
    try {
      final file = await repository.downloadPdf(id, pdf.fileName);
      if (!isClosed) emit(state.copyWith(busy: false));
      return file;
    } catch (e) {
      if (!isClosed)
        emit(state.copyWith(busy: false, message: userErrorText(e)));
      return null;
    }
  }

  Future<void> replacePdf(TtLocalPdf file) async {
    if (file.sizeBytes > ttInvoicePdfMaxBytes) {
      emit(state.copyWith(message: 'Файл больше 25 МБ'));
      return;
    }
    final done = await _act(
      () => repository.replacePdf(id, file),
      'PDF загружен: ${file.name}',
    );
    if (done && !isClosed) await _loadPdf();
  }
}
