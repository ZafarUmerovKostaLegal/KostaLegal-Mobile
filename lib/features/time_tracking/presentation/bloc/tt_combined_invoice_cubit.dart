import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/repositories/tt_combined_templates.dart';
import '../../domain/repositories/tt_invoices_repository.dart';
import '../../domain/tt_combined_logic.dart';
import '../../domain/tt_invoice_logic.dart';
import '../../domain/tt_report_period.dart';

part 'tt_combined_invoice_state.dart';

class TtCombinedInvoiceCubit extends Cubit<TtCombinedInvoiceState> {
  TtCombinedInvoiceCubit({
    required this.invoices,
    required this.reports,
    required this.templates,
    required this.today,
  }) : super(
         TtCombinedInvoiceState(
           issueDate: ttIsoDate(today),
           dueDate: ttIsoDate(
             DateTime(today.year, today.month, today.day + 30),
           ),
           from: ttPeriodToDates(today, TtPeriodGranularity.month).dateFrom,
           to: ttPeriodToDates(today, TtPeriodGranularity.month).dateTo,
         ),
       );

  final TtInvoicesRepository invoices;
  final TtReportsRepository reports;
  final TtCombinedTemplates templates;
  final DateTime today;
  List<CombinedStaff> _staff = const [];
  int _token = 0;

  Future<void> start() async {
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final (directory, confirmed) = await ttBoth(
        invoices.loadDirectory(),
        reports.listConfirmedConfirmations(),
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          loading: false,
          directory: directory,
          confirmed: confirmed,
          templates: templates.read(),
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  void _say(String text) => emit(state.copyWith(message: text));

  TtCombinedInvoiceState _cleared(TtCombinedInvoiceState next) {
    _token++;
    return next.copyWith(
      packs: () => null,
      loadingLines: false,
      failures: const [],
      unpaid: const [],
      unsigned: const [],
    );
  }

  static List<CombinedPayer> _even(List<CombinedPayer> payers) {
    final percents = equalPercents(payers.length);
    return [
      for (final (i, payer) in payers.indexed)
        CombinedPayer(clientId: payer.clientId, percent: percents[i]),
    ];
  }

  void setPayer(int index, String clientId) => emit(
    state.copyWith(
      payers: [
        for (final (i, payer) in state.payers.indexed)
          i == index
              ? CombinedPayer(clientId: clientId, percent: payer.percent)
              : payer,
      ],
    ),
  );

  void addPayer() {
    if (state.payers.length >= combinedMaxPayers) return;
    emit(
      state.copyWith(
        evenSplit: true,
        payers: _even([
          ...state.payers,
          const CombinedPayer(clientId: '', percent: 0),
        ]),
      ),
    );
  }

  void removePayer(int index) {
    if (index == 0) return;
    emit(
      state.copyWith(
        evenSplit: true,
        payers: _even([...state.payers]..removeAt(index)),
      ),
    );
  }

  void setPercent(int index, String raw) {
    final value = ttParseMoney(raw);
    if (value == null || value <= 0 || value >= 100) {
      return _say('Доля должна быть больше 0 и меньше 100%');
    }
    emit(
      state.copyWith(
        evenSplit: false,
        payers: [
          for (final (i, payer) in state.payers.indexed)
            i == index
                ? CombinedPayer(clientId: payer.clientId, percent: value)
                : payer,
        ],
      ),
    );
  }

  void splitEvenly() =>
      emit(state.copyWith(evenSplit: true, payers: _even(state.payers)));

  void setProjects(List<String> ids, {bool confirmedPeriod = false}) {
    final period = confirmedPeriod
        ? combinedConfirmedPeriod(state.confirmed, ids)
        : null;
    emit(
      _cleared(
        state.copyWith(projectIds: ids, from: period?.from, to: period?.to),
      ),
    );
    final owners = {for (final project in state.projects) project.clientId};
    if (state.payers.first.clientId.isEmpty && owners.length == 1) {
      setPayer(0, owners.single);
    }
  }

  void setPeriod(String from, String to) =>
      emit(_cleared(state.copyWith(from: from, to: to)));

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

  void setAllocation(CombinedAllocation value) =>
      emit(state.copyWith(allocation: value));

  void setLayout(CombinedLayout value) => emit(state.copyWith(layout: value));

  void setSkipOnce(bool value) =>
      emit(_cleared(state.copyWith(skipOnce: value)));

  void applyTemplate(String id) {
    final template = state.templates.where((t) => t.id == id).firstOrNull;
    if (template == null) return;
    final open = {for (final project in state.openProjects) project.id};
    final known = {for (final client in state.clients) client.id};
    String payer(String clientId) => known.contains(clientId) ? clientId : '';
    final split = [
      for (final p in template.split)
        CombinedPayer(clientId: payer(p.clientId), percent: p.percent),
    ];
    final even = equalPercents(split.length);
    final missing = template.projectIds.where((p) => !open.contains(p)).length;
    emit(
      _cleared(
        state.copyWith(
          templateId: id,
          feeTitle: template.feeTitle,
          allocation: template.allocation,
          layout: template.layout,
          projectIds: [
            for (final project in template.projectIds)
              if (open.contains(project)) project,
          ],
          payers: split.length > 1
              ? split
              : [
                  CombinedPayer(
                    clientId: payer(template.payerId),
                    percent: 100,
                  ),
                ],
          evenSplit:
              split.length < 2 ||
              split.indexed.every(
                (e) => (e.$2.percent - even[e.$1]).abs() <= 0.011,
              ),
          message: missing == 0
              ? null
              : 'Закрытые проекты из шаблона пропущены: $missing',
        ),
      ),
    );
  }

  Future<void> saveTemplate(String rawName, String feeTitle) async {
    final name = rawName.trim();
    if (name.isEmpty) return _say('Назовите шаблон');
    if (state.payers.first.clientId.isEmpty || state.projectIds.isEmpty) {
      return _say('Сначала выберите плательщика и проекты');
    }
    final same = state.templates.where((t) => t.name == name).firstOrNull;
    final template = CombinedTemplate(
      id: same?.id ?? '${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      payerId: state.payers.first.clientId,
      projectIds: state.projectIds,
      allocation: state.allocation,
      layout: state.layout,
      feeTitle: feeTitle.trim(),
      split: state.split ? state.payers : const [],
    );
    await _writeTemplates(
      [
        for (final t in state.templates)
          if (t.id != template.id) t,
        template,
      ],
      template.id,
      'Шаблон сохранён на этом устройстве',
    );
  }

  Future<void> removeTemplate(String id) => _writeTemplates(
    [
      for (final t in state.templates)
        if (t.id != id) t,
    ],
    state.templateId == id ? '' : state.templateId,
    'Шаблон удалён',
  );

  Future<void> _writeTemplates(
    List<CombinedTemplate> next,
    String selected,
    String done,
  ) async {
    try {
      await templates.write(next);
      if (isClosed) return;
      emit(
        state.copyWith(templates: next, templateId: selected, message: done),
      );
    } catch (e) {
      if (!isClosed) _say(userErrorText(e));
    }
  }

  Future<void> loadLines() async {
    if (state.projectIds.isEmpty) return _say('Выберите хотя бы один проект');
    emit(_cleared(state).copyWith(loadingLines: true));
    final token = _token;
    bool stale() => isClosed || token != _token;
    final confirmed = await _confirmed();
    if (stale()) return;
    if (confirmed == null) {
      emit(
        state.copyWith(
          loadingLines: false,
          message: 'Не удалось проверить подписи партнёров. Повторите попытку',
        ),
      );
      return;
    }
    emit(state.copyWith(confirmed: confirmed));
    final results = await Future.wait([
      for (final project in state.projects) _load(project),
    ]);
    if (stale()) return;
    final loaded = state.copyWith(
      loadingLines: false,
      packs: () => [for (final r in results) ?r.pack],
      failures: [for (final r in results) ?r.failure],
      unpaid: [for (final r in results) ?r.unpaid],
      unsigned: _unsigned(confirmed),
    );
    emit(
      loaded.failures.isEmpty && !loaded.hasLines && loaded.unpaid.isEmpty
          ? loaded.copyWith(
              message: 'За период нет невыставленных часов и расходов',
            )
          : loaded,
    );
  }

  Future<List<TtPartnerConfirmation>?> _confirmed() async {
    if (state.skipOnce) return state.confirmed;
    try {
      return await reports.listConfirmedConfirmations();
    } catch (_) {
      return null;
    }
  }

  List<String> _unsigned(List<TtPartnerConfirmation> confirmed) => [
    if (!state.skipOnce)
      for (final project in state.projects)
        if (!project.skipsConfirmation &&
            ttConfirmedCovering(confirmed, project.id, state.from, state.to) ==
                null)
          project.name,
  ];

  Future<({CombinedPack? pack, String? failure, CombinedUnpaid? unpaid})> _load(
    TtInvoiceProject project,
  ) async {
    final TtCombinedInvoiceState(:from, :to, :confirmed, :skipOnce) = state;
    try {
      final (blocking, lines) = await ttBoth(
        invoices.blockingExpenses(project.id),
        ttBoth(
          invoices.unbilledTime(project.id, from, to),
          invoices.unbilledExpenses(project.id, from, to),
        ),
      );
      final confirmation = skipOnce || project.skipsConfirmation
          ? null
          : ttConfirmedCovering(confirmed, project.id, from, to);
      final snapshot = confirmation?.snapshotId ?? '';
      final signed = snapshot.isEmpty
          ? const <String>{}
          : await invoices.confirmedEntryIds(snapshot);
      final (time, expenses) = lines;
      final own = [
        for (final line in time)
          if (signed.isEmpty || signed.contains(line.id)) line,
      ];
      return (
        pack: CombinedPack(
          project: project,
          clientName: state.clientName(project.clientId),
          time: own,
          expenses: expenses,
          unsigned: time.length - own.length,
        ),
        failure: null,
        unpaid: blocking.isEmpty
            ? null
            : (project: project.name, expenses: blocking),
      );
    } catch (e) {
      return (
        pack: null,
        failure: '${project.name}: ${userErrorText(e)}',
        unpaid: null,
      );
    }
  }

  Future<CombinedReport> report(String feeTitle) async {
    if (_staff.isEmpty) _staff = await invoices.staff();
    final s = state;
    return combinedReport(
      feeTitle: feeTitle,
      currency: s.currency,
      layout: s.layout,
      packs: s.loaded,
      shares: s.shares,
      staff: _staff,
    );
  }

  Future<void> submit({String number = '', String feeTitle = ''}) async {
    if (state.submitting || state.loadingLines) return;
    if (state.problem case final problem?) return _say(problem);
    emit(state.copyWith(submitting: true));
    final snapshot = state;
    try {
      final unpaid = <CombinedUnpaid>[];
      for (final project in snapshot.projects) {
        final expenses = await invoices.blockingExpenses(project.id);
        if (expenses.isNotEmpty) {
          unpaid.add((project: project.name, expenses: expenses));
        }
      }
      final unsigned = _unsigned(
        snapshot.skipOnce
            ? const []
            : await reports.listConfirmedConfirmations(),
      );
      if (isClosed) return;
      if (unpaid.isNotEmpty || unsigned.isNotEmpty) {
        final next = state.copyWith(
          submitting: false,
          unpaid: unpaid,
          unsigned: unsigned,
        );
        emit(next.copyWith(message: next.problem));
        return;
      }
      final document = await report(feeTitle);
      await invoices.ensureRates({
        snapshot.from,
        snapshot.to,
        snapshot.issueDate,
        for (final pack in snapshot.loaded)
          for (final expense in pack.expenses)
            if (expense.date.isNotEmpty) expense.date,
      }, snapshot.currency);
      final outcome = await _create(snapshot, document, number, feeTitle);
      if (!isClosed) emit(state.copyWith(submitting: false, outcome: outcome));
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
          message: taken && number.trim().isNotEmpty
              ? 'Счёт с таким номером уже есть. Укажите другой номер '
                    'или оставьте поле пустым'
              : text,
        ),
      );
    }
  }

  Future<CombinedOutcome> _create(
    TtCombinedInvoiceState s,
    CombinedReport document,
    String number,
    String feeTitle,
  ) async {
    final amounts = s.amounts;
    final rows = <PayerRow>[
      for (final (i, payer) in s.payers.indexed)
        (
          clientId: payer.clientId,
          name: s.clientName(payer.clientId),
          percent: payer.percent,
          amount: amounts[i],
        ),
    ];
    final title = feeTitle.trim();
    CombinedDraft draft(int index) {
      final shares = combinedShareNote(s.shares);
      final note = s.split
          ? '${combinedSplitNote(rows, index, s.total, s.currency)}\n\n$shares'
          : shares;
      final main = index == 0;
      return CombinedDraft(
        clientId: rows[index].clientId,
        issueDate: s.issueDate,
        dueDate: s.dueDate,
        currency: s.currency,
        amount: rows[index].amount,
        serviceDescription: title.isEmpty ? combinedServiceDefault : title,
        clientNote: note,
        internalNote: [
          s.allocation == CombinedAllocation.equal
              ? 'Equal split'
              : 'Hours split',
          if (!main)
            'Time and expenses are closed by the invoice of ${rows.first.name}.',
          note,
        ].join('\n'),
        main: main,
        number: main ? number.trim() : '',
        periodFrom: s.from,
        periodTo: s.to,
        timeIds: [
          if (main)
            for (final pack in s.loaded)
              for (final line in pack.time) line.id,
        ],
        expenseIds: [
          if (main)
            for (final pack in s.loaded)
              for (final expense in pack.expenses) expense.id,
        ],
      );
    }

    final first = await invoices.createCombined(draft(0));
    final problems = <String>[...await _attach(first, document, rows[0].name)];
    var count = 1;
    for (var i = 1; i < rows.length; i++) {
      try {
        final part = await invoices.createCombined(draft(i));
        count++;
        problems.addAll(await _attach(part, document, rows[i].name));
      } catch (e) {
        problems.add(
          '${rows[i].name}: счёт на ${s.currency} '
          '${rows[i].amount.toStringAsFixed(2)} не создан — '
          '${userErrorText(e)}. Создайте его вручную на эту сумму.',
        );
      }
    }
    return CombinedOutcome(id: first.id, count: count, problems: problems);
  }

  Future<List<String>> _attach(
    TtInvoice invoice,
    CombinedReport document,
    String payer,
  ) async {
    Object? problem;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await invoices.saveCombinedReport(invoice.id, document);
        return const [];
      } catch (e) {
        problem = e;
      }
    }
    return [
      '$payer: счёт ${invoice.title} создан, но общий отчёт не сохранился — '
          '${userErrorText(problem!)}. Удалите черновик и создайте счёт заново.',
    ];
  }
}
