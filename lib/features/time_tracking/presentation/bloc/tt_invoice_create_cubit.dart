import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/repositories/tt_invoices_repository.dart';
import '../../domain/tt_invoice_logic.dart';
import '../../domain/tt_report_period.dart';

class TtInvoicePreset {
  const TtInvoicePreset({
    required this.projectId,
    required this.from,
    required this.to,
  });

  final String projectId;
  final String from;
  final String to;
}

class TtInvoiceForm extends Equatable {
  const TtInvoiceForm({
    this.number = '',
    this.extraFee = '',
    this.extraFeeDescription = '',
    this.services = const [],
  });

  final String number;
  final String extraFee;
  final String extraFeeDescription;
  final List<({String description, String amount})> services;

  @override
  List<Object?> get props => [number, extraFee, extraFeeDescription, services];
}

class TtInvoiceCreateState extends Equatable {
  const TtInvoiceCreateState({
    required this.issueDate,
    required this.dueDate,
    required this.periodFrom,
    required this.periodTo,
    this.loading = true,
    this.error,
    this.directory = const TtInvoiceDirectory(),
    this.confirmed = const [],
    this.clientId = '',
    this.projectId = '',
    this.skipOnce = false,
    this.savingSkip = false,
    this.loadingLines = false,
    this.linesLoaded = false,
    this.time = const [],
    this.expenses = const [],
    this.pickedTime = const {},
    this.pickedExpenses = const {},
    this.unsigned = false,
    this.unpaid = const [],
    this.ownAmount = false,
    this.ownCurrency = 'USD',
    this.withExtraFee = false,
    this.submitting = false,
    this.createdId,
    this.message,
    this.messageId = 0,
  });

  final bool loading;
  final String? error;
  final TtInvoiceDirectory directory;
  final List<TtPartnerConfirmation> confirmed;
  final String clientId;
  final String projectId;
  final String issueDate;
  final String dueDate;
  final String periodFrom;
  final String periodTo;
  final bool skipOnce;
  final bool savingSkip;
  final bool loadingLines;
  final bool linesLoaded;
  final List<TtUnbilledTime> time;
  final List<TtUnbilledExpense> expenses;
  final Set<String> pickedTime;
  final Set<String> pickedExpenses;
  final bool unsigned;
  final List<TtBlockingExpense> unpaid;
  final bool ownAmount;
  final String ownCurrency;
  final bool withExtraFee;
  final bool submitting;
  final String? createdId;
  final String? message;
  final int messageId;

  TtInvoiceClient? get client => directory.client(clientId);

  TtInvoiceProject? get project => directory.project(projectId);

  bool get skipsConfirmation =>
      skipOnce || (project?.skipsConfirmation ?? false);

  TtPartnerConfirmation? get latestConfirmed =>
      ttLatestConfirmed(confirmed, projectId);

  String get currency {
    final own = project?.currency ?? '';
    if (own.isNotEmpty) return own;
    final fallback = client?.currency ?? '';
    return fallback.isEmpty ? 'USD' : fallback;
  }

  String get invoiceCurrency => ownAmount ? ownCurrency : currency;

  double get timeTotal => ttRoundMoney(
    time
        .where((t) => pickedTime.contains(t.id))
        .fold(0, (sum, t) => sum + t.amount),
  );

  double get hoursTotal => time
      .where((t) => pickedTime.contains(t.id))
      .fold(0, (sum, t) => sum + t.hours);

  List<TtUnbilledExpense> get chosenExpenses => [
    for (final e in expenses)
      if (pickedExpenses.contains(e.id)) e,
  ];

  double? get expensesTotal => ttExpensesIn(invoiceCurrency, chosenExpenses);

  TtInvoiceCreateState copyWith({
    bool? loading,
    String? Function()? error,
    TtInvoiceDirectory? directory,
    List<TtPartnerConfirmation>? confirmed,
    String? clientId,
    String? projectId,
    String? issueDate,
    String? dueDate,
    String? periodFrom,
    String? periodTo,
    bool? skipOnce,
    bool? savingSkip,
    bool? loadingLines,
    bool? linesLoaded,
    List<TtUnbilledTime>? time,
    List<TtUnbilledExpense>? expenses,
    Set<String>? pickedTime,
    Set<String>? pickedExpenses,
    bool? unsigned,
    List<TtBlockingExpense>? unpaid,
    bool? ownAmount,
    String? ownCurrency,
    bool? withExtraFee,
    bool? submitting,
    String? createdId,
    String? message,
  }) => TtInvoiceCreateState(
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    directory: directory ?? this.directory,
    confirmed: confirmed ?? this.confirmed,
    clientId: clientId ?? this.clientId,
    projectId: projectId ?? this.projectId,
    issueDate: issueDate ?? this.issueDate,
    dueDate: dueDate ?? this.dueDate,
    periodFrom: periodFrom ?? this.periodFrom,
    periodTo: periodTo ?? this.periodTo,
    skipOnce: skipOnce ?? this.skipOnce,
    savingSkip: savingSkip ?? this.savingSkip,
    loadingLines: loadingLines ?? this.loadingLines,
    linesLoaded: linesLoaded ?? this.linesLoaded,
    time: time ?? this.time,
    expenses: expenses ?? this.expenses,
    pickedTime: pickedTime ?? this.pickedTime,
    pickedExpenses: pickedExpenses ?? this.pickedExpenses,
    unsigned: unsigned ?? this.unsigned,
    unpaid: unpaid ?? this.unpaid,
    ownAmount: ownAmount ?? this.ownAmount,
    ownCurrency: ownCurrency ?? this.ownCurrency,
    withExtraFee: withExtraFee ?? this.withExtraFee,
    submitting: submitting ?? this.submitting,
    createdId: createdId ?? this.createdId,
    message: message ?? this.message,
    messageId: message == null ? messageId : messageId + 1,
  );

  @override
  List<Object?> get props => [
    loading,
    error,
    directory,
    confirmed,
    clientId,
    projectId,
    issueDate,
    dueDate,
    periodFrom,
    periodTo,
    skipOnce,
    savingSkip,
    loadingLines,
    linesLoaded,
    time,
    expenses,
    pickedTime,
    pickedExpenses,
    unsigned,
    unpaid,
    ownAmount,
    ownCurrency,
    withExtraFee,
    submitting,
    createdId,
    message,
    messageId,
  ];
}

class TtInvoiceCreateCubit extends Cubit<TtInvoiceCreateState> {
  TtInvoiceCreateCubit({
    required this.invoices,
    required this.reports,
    required this.today,
    this.preset,
  }) : super(
         TtInvoiceCreateState(
           issueDate: ttIsoDate(today),
           dueDate: ttIsoDate(
             DateTime(today.year, today.month, today.day + 30),
           ),
           periodFrom:
               preset?.from ??
               ttPeriodToDates(today, TtPeriodGranularity.month).dateFrom,
           periodTo:
               preset?.to ??
               ttPeriodToDates(today, TtPeriodGranularity.month).dateTo,
         ),
       );

  final TtInvoicesRepository invoices;
  final TtReportsRepository reports;
  final DateTime today;
  final TtInvoicePreset? preset;
  int _token = 0;

  Future<void> start() async {
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final directory = await invoices.loadDirectory();
      if (isClosed) return;
      emit(state.copyWith(directory: directory.billable, loading: false));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
      return;
    }
    final project = state.directory.project(preset?.projectId ?? '');
    if (project != null) {
      emit(
        state.copyWith(
          clientId: project.clientId,
          projectId: project.id,
          withExtraFee: project.extraFee > 0,
          loadingLines: true,
        ),
      );
    } else if (preset != null) {
      emit(
        state.copyWith(message: 'Проект закрыт: счёт по нему создать нельзя'),
      );
    }
    await _loadConfirmed();
  }

  Future<void> _loadConfirmed() async {
    try {
      final confirmed = await reports.listConfirmedConfirmations();
      if (isClosed) return;
      emit(state.copyWith(confirmed: confirmed));
    } catch (_) {
      if (isClosed) return;
    }
    if (state.projectId.isNotEmpty) await _projectChanged();
  }

  void selectClient(String id) {
    if (id == state.clientId) return;
    final projects = state.directory.projectsOf(id);
    _token++;
    emit(_withoutLines(state.copyWith(clientId: id, projectId: '')));
    if (projects.length == 1) selectProject(projects.single.id);
  }

  Future<void> selectProject(String id) async {
    if (id == state.projectId) return;
    final project = state.directory.project(id);
    emit(
      _withoutLines(
        state.copyWith(
          projectId: id,
          clientId: project?.clientId,
          skipOnce: false,
          withExtraFee: (project?.extraFee ?? 0) > 0,
        ),
      ),
    );
    if (state.ownAmount) emit(state.copyWith(ownCurrency: _ownCurrency()));
    await _projectChanged();
  }

  TtInvoiceCreateState _withoutLines(TtInvoiceCreateState next) =>
      next.copyWith(
        time: const [],
        expenses: const [],
        pickedTime: const {},
        pickedExpenses: const {},
        linesLoaded: false,
        loadingLines: false,
        unsigned: false,
        unpaid: const [],
      );

  Future<void> _projectChanged() async {
    final latest = state.latestConfirmed;
    final fixed = preset?.projectId == state.projectId;
    if (!state.skipsConfirmation && latest != null && !fixed) {
      emit(
        state.copyWith(periodFrom: latest.dateFrom, periodTo: latest.dateTo),
      );
    }
    await loadLines();
  }

  Future<void> setPeriod(String from, String to) async {
    if (!state.skipsConfirmation) return;
    emit(state.copyWith(periodFrom: from, periodTo: to));
    await loadLines();
  }

  void setIssueDate(String date) => emit(
    state.copyWith(
      issueDate: date,
      dueDate: state.dueDate.compareTo(date) < 0 ? date : null,
    ),
  );

  void setDueDate(String date) {
    if (date.compareTo(state.issueDate) >= 0) {
      emit(state.copyWith(dueDate: date));
    }
  }

  Future<void> setSkipOnce(bool value) async {
    if (state.projectId.isEmpty) return;
    emit(state.copyWith(skipOnce: value));
    await _projectChanged();
  }

  Future<void> setSkipAlways(bool value) async {
    final project = state.project;
    if (project == null || state.savingSkip) return;
    emit(state.copyWith(savingSkip: true));
    try {
      await invoices.setSkipsConfirmation(project, value);
      if (isClosed) return;
      final next = TtInvoiceProject(
        id: project.id,
        clientId: project.clientId,
        name: project.name,
        code: project.code,
        currency: project.currency,
        closed: project.closed,
        skipsConfirmation: value,
        extraFee: project.extraFee,
        extraFeeDescription: project.extraFeeDescription,
      );
      emit(
        state.copyWith(
          savingSkip: false,
          directory: state.directory.withProject(next),
        ),
      );
      if (state.projectId == project.id) await _projectChanged();
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(savingSkip: false, message: userErrorText(e)));
    }
  }

  void setExtraFee(bool value) => emit(state.copyWith(withExtraFee: value));

  Future<void> setOwnAmount(bool value) async {
    emit(
      state.copyWith(
        ownAmount: value,
        ownCurrency: value ? _ownCurrency() : null,
      ),
    );
    if (state.unsigned || (value && !state.linesLoaded)) await loadLines();
  }

  String _ownCurrency() =>
      ttInvoiceCurrencies.contains(state.currency) ? state.currency : 'USD';

  void setOwnCurrency(String value) => emit(state.copyWith(ownCurrency: value));

  void toggleTime(String id) =>
      emit(state.copyWith(pickedTime: _toggled(state.pickedTime, id)));

  void toggleExpense(String id) =>
      emit(state.copyWith(pickedExpenses: _toggled(state.pickedExpenses, id)));

  static Set<String> _toggled(Set<String> set, String id) =>
      set.contains(id) ? ({...set}..remove(id)) : {...set, id};

  void pickAllTime(bool all) => emit(
    state.copyWith(pickedTime: all ? {for (final t in state.time) t.id} : {}),
  );

  void pickAllExpenses(bool all) => emit(
    state.copyWith(
      pickedExpenses: all ? {for (final e in state.expenses) e.id} : {},
    ),
  );

  Future<void> loadLines() async {
    final project = state.projectId;
    if (project.isEmpty) return;
    final token = ++_token;
    bool stale() => isClosed || token != _token;
    emit(_withoutLines(state).copyWith(loadingLines: true));
    final TtInvoiceCreateState(:periodFrom, :periodTo) = state;
    try {
      final unpaid = await invoices.blockingExpenses(project);
      if (stale()) return;
      if (unpaid.isNotEmpty) {
        emit(state.copyWith(unpaid: unpaid, loadingLines: false));
        return;
      }
      final confirmation = state.skipsConfirmation
          ? null
          : await _confirmationFor(project, periodFrom, periodTo);
      if (stale()) return;
      if (!state.skipsConfirmation && confirmation == null) {
        final expenses = state.ownAmount
            ? await invoices.unbilledExpenses(project, periodFrom, periodTo)
            : const <TtUnbilledExpense>[];
        if (stale()) return;
        emit(
          state.copyWith(
            unsigned: true,
            expenses: expenses,
            pickedExpenses: {for (final e in expenses) e.id},
            linesLoaded: state.ownAmount,
            loadingLines: false,
          ),
        );
        return;
      }
      final (time, expenses) = await ttBoth(
        invoices.unbilledTime(project, periodFrom, periodTo),
        invoices.unbilledExpenses(project, periodFrom, periodTo),
      );
      final signed = await _signedEntries(confirmation?.snapshotId ?? '');
      if (stale()) return;
      final rows = [
        for (final t in time)
          if (signed.isEmpty || signed.contains(t.id)) t,
      ];
      emit(
        state.copyWith(
          time: rows,
          expenses: expenses,
          pickedTime: {for (final t in rows) t.id},
          pickedExpenses: {for (final e in expenses) e.id},
          linesLoaded: true,
          loadingLines: false,
        ),
      );
    } catch (e) {
      if (stale()) return;
      emit(state.copyWith(loadingLines: false, message: userErrorText(e)));
    }
  }

  Future<TtPartnerConfirmation?> _confirmationFor(
    String project,
    String from,
    String to,
  ) async => ttConfirmedFor(
    await reports.listConfirmedConfirmations(),
    project,
    from,
    to,
  );

  Future<Set<String>> _signedEntries(String snapshotId) async {
    if (snapshotId.isEmpty) return const {};
    try {
      return await invoices.confirmedEntryIds(snapshotId);
    } catch (_) {
      return const {};
    }
  }

  String? _validate(TtInvoiceForm form) {
    if (state.clientId.isEmpty) return 'Выберите клиента';
    if (state.projectId.isEmpty) return 'Выберите проект';
    if (state.ownAmount) {
      if (form.services.isEmpty ||
          form.services.any((s) => (ttParseMoney(s.amount) ?? 0) <= 0)) {
        return 'Укажите сумму каждого пункта больше 0';
      }
      if (form.services.any((s) => s.description.trim().isEmpty)) {
        return 'Укажите описание для каждого пункта';
      }
      return null;
    }
    if (state.withExtraFee && (ttParseMoney(form.extraFee) ?? 0) <= 0) {
      return 'Укажите фиксированную сумму больше нуля или выключите её';
    }
    if (state.pickedTime.isEmpty && state.pickedExpenses.isEmpty) {
      return 'Отметьте хотя бы одну запись времени или расход';
    }
    return null;
  }

  Future<void> submit(TtInvoiceForm form) async {
    if (state.submitting || state.loadingLines) return;
    if (_validate(form) case final problem?) {
      emit(state.copyWith(message: problem));
      return;
    }
    emit(state.copyWith(submitting: true));
    try {
      final snapshot = state;
      final project = snapshot.projectId;
      final unpaid = await invoices.blockingExpenses(project);
      if (isClosed) return;
      if (unpaid.isNotEmpty) {
        emit(
          state.copyWith(
            submitting: false,
            unpaid: unpaid,
            message: 'В проекте есть неоплаченные расходы',
          ),
        );
        return;
      }
      final closing =
          snapshot.pickedTime.isNotEmpty || snapshot.pickedExpenses.isNotEmpty;
      final needsSignatures =
          closing &&
          !snapshot.skipsConfirmation &&
          !(snapshot.ownAmount && snapshot.pickedTime.isEmpty);
      if (needsSignatures &&
          await _confirmationFor(
                project,
                snapshot.periodFrom,
                snapshot.periodTo,
              ) ==
              null) {
        if (isClosed) return;
        emit(
          state.copyWith(
            submitting: false,
            unsigned: true,
            message: 'Отчёт за период подписан не всеми партнёрами',
          ),
        );
        return;
      }
      final draft = _draft(snapshot, form);
      await invoices.ensureRates(_rateDates(snapshot, closing), draft.currency);
      final created = await invoices.create(draft);
      if (isClosed) return;
      emit(state.copyWith(submitting: false, createdId: created.id));
    } catch (e) {
      if (isClosed) return;
      final text = userErrorText(e);
      final taken = RegExp(
        '409|уже существует|already exists',
        caseSensitive: false,
      ).hasMatch(text);
      emit(
        state.copyWith(
          submitting: false,
          message: taken && form.number.trim().isNotEmpty
              ? 'Счёт с таким номером уже есть. Укажите другой номер '
                    'или оставьте поле пустым'
              : text,
        ),
      );
    }
  }

  static Set<String> _rateDates(TtInvoiceCreateState s, bool closing) => {
    if (closing) ...[s.periodFrom, s.periodTo],
    s.issueDate,
    for (final e in s.chosenExpenses)
      if (e.date.isNotEmpty) e.date,
    if (s.ownAmount) ttPreviousMonthEnd(s.issueDate),
  };

  static TtInvoiceDraft _draft(TtInvoiceCreateState s, TtInvoiceForm form) {
    final fee = s.ownAmount || !s.withExtraFee
        ? null
        : ttParseMoney(form.extraFee);
    final note = form.extraFeeDescription.trim();
    final dropsProjectFee = !s.ownAmount && (s.project?.extraFee ?? 0) > 0;
    return TtInvoiceDraft(
      clientId: s.clientId,
      projectId: s.projectId,
      issueDate: s.issueDate,
      dueDate: s.dueDate,
      number: form.number.trim(),
      currency: s.invoiceCurrency,
      timeIds: [
        for (final t in s.time)
          if (s.pickedTime.contains(t.id)) t.id,
      ],
      expenseIds: [for (final e in s.chosenExpenses) e.id],
      periodFrom: s.periodFrom,
      periodTo: s.periodTo,
      skipConfirmation: s.skipsConfirmation,
      extraFee: fee ?? (dropsProjectFee ? 0 : null),
      extraFeeDescription: fee == null
          ? null
          : (note.isEmpty ? ttExtraFeeDefaultDescription : note),
      services: [
        if (s.ownAmount)
          for (final line in form.services)
            TtServiceLine(
              description: line.description.trim(),
              amount: ttParseMoney(line.amount) ?? 0,
            ),
      ],
    );
  }
}
