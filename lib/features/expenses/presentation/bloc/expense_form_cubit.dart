import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/expense.dart';
import '../../domain/expense_form.dart';
import '../../domain/expense_money.dart';
import '../../domain/expense_report.dart';
import '../../domain/repositories/expenses_repository.dart';

typedef ExpenseFile = ({String path, String name, int size});

class ExpenseLookup<T> extends Equatable {
  const ExpenseLookup({
    this.items = const [],
    this.loading = false,
    this.error,
  });

  final List<T> items;
  final bool loading;
  final String? error;

  @override
  List<Object?> get props => [items, loading, error];
}

enum ExpenseSaving { draft, submit }

class ExpenseFormState extends Equatable {
  const ExpenseFormState({
    required this.values,
    this.errors = const {},
    this.ratesLoading = false,
    this.ratesError,
    this.partners = const ExpenseLookup(),
    this.projects = const ExpenseLookup(),
    this.categories = const ExpenseLookup(),
    this.routing,
    this.existing = const [],
    this.documents = const [],
    this.receipts = const [],
    this.saving,
    this.error,
    this.saved,
    this.done = false,
  });

  final ExpenseFormValues values;
  final Map<ExpenseField, String> errors;
  final bool ratesLoading;
  final String? ratesError;
  final ExpenseLookup<ExpensePerson> partners;
  final ExpenseLookup<ExpenseProjectOption> projects;
  final ExpenseLookup<ExpenseCategoryOption> categories;
  final ApprovalRouting? routing;
  final List<ExpenseAttachment> existing;
  final List<ExpenseFile> documents;
  final List<ExpenseFile> receipts;
  final ExpenseSaving? saving;
  final String? error;
  final Expense? saved;
  final bool done;

  bool get busy => saving != null;

  ExpenseFormFiles get files => ExpenseFormFiles(
    existing: existing,
    documents: documents.length,
    receipts: receipts.length,
  );

  ExpenseFormState copyWith({
    ExpenseFormValues? values,
    Map<ExpenseField, String>? errors,
    bool? ratesLoading,
    String? Function()? ratesError,
    ExpenseLookup<ExpensePerson>? partners,
    ExpenseLookup<ExpenseProjectOption>? projects,
    ExpenseLookup<ExpenseCategoryOption>? categories,
    ApprovalRouting? routing,
    List<ExpenseAttachment>? existing,
    List<ExpenseFile>? documents,
    List<ExpenseFile>? receipts,
    ExpenseSaving? Function()? saving,
    String? Function()? error,
    Expense? saved,
    bool? done,
  }) => ExpenseFormState(
    values: values ?? this.values,
    errors: errors ?? this.errors,
    ratesLoading: ratesLoading ?? this.ratesLoading,
    ratesError: ratesError == null ? this.ratesError : ratesError(),
    partners: partners ?? this.partners,
    projects: projects ?? this.projects,
    categories: categories ?? this.categories,
    routing: routing ?? this.routing,
    existing: existing ?? this.existing,
    documents: documents ?? this.documents,
    receipts: receipts ?? this.receipts,
    saving: saving == null ? this.saving : saving(),
    error: error == null ? this.error : error(),
    saved: saved ?? this.saved,
    done: done ?? this.done,
  );

  @override
  List<Object?> get props => [
    values,
    errors,
    ratesLoading,
    ratesError,
    partners,
    projects,
    categories,
    routing,
    existing,
    documents,
    receipts,
    saving,
    error,
    saved,
    done,
  ];
}

class ExpenseFormCubit extends Cubit<ExpenseFormState> {
  ExpenseFormCubit({
    required ExpensesRepository repository,
    required this.scope,
    Expense? expense,
    DateTime Function()? now,
  }) : _repository = repository,
       _now = now ?? DateTime.now,
       _id = expense?.id,
       creating = expense == null,
       initialType = expense?.expenseType,
       super(
         ExpenseFormState(
           values: expense == null
               ? ExpenseFormValues.blank(scope, (now ?? DateTime.now)())
               : ExpenseFormValues.of(expense, (now ?? DateTime.now)()),
           existing: expense?.attachments ?? const [],
         ),
       ) {
    _loadRates();
    _loadForType();
    _loadCategories();
    if (scope != ExpenseFormScope.partner) _loadRouting();
  }

  final ExpensesRepository _repository;
  final DateTime Function() _now;
  final ExpenseFormScope scope;
  final bool creating;
  final String? initialType;
  String? _id;
  ExpenseInput? _stored;

  DateTime get today => expenseDay(_now());

  void _put(ExpenseFormState next) {
    if (!isClosed) emit(next);
  }

  void _edit(ExpenseFormValues values, [Set<ExpenseField> fixed = const {}]) {
    if (state.busy) return;
    emit(
      state.copyWith(
        values: values,
        errors: {
          for (final MapEntry(:key, :value) in state.errors.entries)
            if (!fixed.contains(key)) key: value,
        },
        error: () => null,
      ),
    );
  }

  Future<void> _loadRates() async {
    final date = state.values.date;
    _put(state.copyWith(ratesLoading: true, ratesError: () => null));
    final result = await _repository.cbuRates(expenseIsoDate(date));
    if (isClosed || state.values.date != date) return;
    result.fold(
      (f) => _put(
        state.copyWith(ratesLoading: false, ratesError: () => f.message),
      ),
      (rates) => _put(
        state.copyWith(
          ratesLoading: false,
          values: state.values.withRates(rates),
          errors: {...state.errors}..remove(ExpenseField.rate),
        ),
      ),
    );
  }

  void _loadForType() {
    if (state.values.isPartner) loadPartners();
    if (state.values.isClient) loadProjects();
  }

  Future<void> loadPartners() async {
    if (state.partners.loading || state.partners.items.isNotEmpty) return;
    _put(state.copyWith(partners: const ExpenseLookup(loading: true)));
    final result = await _repository.partners();
    _put(
      state.copyWith(
        partners: result.fold(
          (f) => ExpenseLookup(error: f.message),
          (items) => ExpenseLookup(items: items),
        ),
      ),
    );
  }

  Future<void> loadProjects() async {
    if (state.projects.loading || state.projects.items.isNotEmpty) return;
    _put(state.copyWith(projects: const ExpenseLookup(loading: true)));
    final result = await _repository.projects();
    _put(
      state.copyWith(
        projects: result.fold(
          (f) => ExpenseLookup(error: f.message),
          (items) => ExpenseLookup(items: items),
        ),
      ),
    );
  }

  Future<void> _loadCategories() async {
    final project = state.values.projectId;
    if (project == null) {
      _put(state.copyWith(categories: const ExpenseLookup()));
      return;
    }
    _put(state.copyWith(categories: const ExpenseLookup(loading: true)));
    final result = await _repository.projectCategories(project);
    if (isClosed || state.values.projectId != project) return;
    result.fold(
      (f) => _put(state.copyWith(categories: ExpenseLookup(error: f.message))),
      (items) {
        final chosen = state.values.categoryId;
        final known = items.any((c) => c.id == chosen);
        _put(
          state.copyWith(
            categories: ExpenseLookup(items: items),
            values: known ? null : state.values.withCategory(null),
          ),
        );
      },
    );
  }

  Future<void> _loadRouting() async {
    final result = await _repository.approvalRouting();
    result.fold((_) {}, (routing) => _put(state.copyWith(routing: routing)));
  }

  void retryRates() => _loadRates();

  void retryCategories() => _loadCategories();

  void setDescription(String value) =>
      _edit(state.values.withDescription(value), {ExpenseField.description});

  void setComment(String value) =>
      _edit(state.values.withComment(value), {ExpenseField.comment});

  void setVendor(String value) => _edit(state.values.withVendor(value));

  void setCard(String value) =>
      _edit(state.values.withCard(value), {ExpenseField.card});

  void setAmount(String value) =>
      _edit(state.values.withAmount(value), {ExpenseField.amount});

  void setCurrency(String value) => _edit(state.values.withCurrency(value), {
    ExpenseField.amount,
    ExpenseField.rate,
  });

  void setSubtype(String value) =>
      _edit(state.values.withSubtype(value), {ExpenseField.subtype});

  void setPartner(int? value) => _edit(state.values.withPartner(value));

  void setCategory(String? value) =>
      _edit(state.values.withCategory(value), {ExpenseField.category});

  void setPayment(String value) => _edit(state.values.withPayment(value), {
    ExpenseField.payment,
    ExpenseField.card,
  });

  void setType(String value) {
    final before = state.values;
    _edit(before.withType(value, today), {
      ExpenseField.type,
      ExpenseField.subtype,
      ExpenseField.date,
      ExpenseField.project,
      ExpenseField.category,
      ExpenseField.comment,
      ExpenseField.documents,
    });
    _loadForType();
    _afterEdit(before);
  }

  void setReimbursable(bool value) {
    final before = state.values;
    _edit(before.withReimbursable(value), {
      ExpenseField.project,
      ExpenseField.category,
      ExpenseField.comment,
      ExpenseField.documents,
    });
    _afterEdit(before);
  }

  void setProject(ExpenseProjectOption? project) {
    final before = state.values;
    _edit(before.withProject(project), {
      ExpenseField.project,
      ExpenseField.category,
    });
    _afterEdit(before);
  }

  void setDate(DateTime value) {
    final before = state.values;
    _edit(before.withDate(value), {ExpenseField.date, ExpenseField.rate});
    _afterEdit(before);
  }

  void _afterEdit(ExpenseFormValues before) {
    if (before.date != state.values.date) _loadRates();
    if (before.projectId != state.values.projectId) _loadCategories();
  }

  void addFiles(ExpenseFileKind kind, List<ExpenseFile> files) {
    if (state.busy || files.isEmpty) return;
    final room = expenseAttachmentMaxCount - state.files.total;
    final fits = files.take(room < 0 ? 0 : room).toList();
    final receipt = kind == ExpenseFileKind.receipt;
    emit(
      state.copyWith(
        documents: receipt ? null : [...state.documents, ...fits],
        receipts: receipt ? [...state.receipts, ...fits] : null,
        errors: {...state.errors}..remove(ExpenseField.documents),
        error: () =>
            fits.length < files.length ? expenseAttachmentCountMessage : null,
      ),
    );
  }

  void removeFile(ExpenseFileKind kind, ExpenseFile file) {
    if (state.busy) return;
    final receipt = kind == ExpenseFileKind.receipt;
    emit(
      state.copyWith(
        documents: receipt ? null : ([...state.documents]..remove(file)),
        receipts: receipt ? ([...state.receipts]..remove(file)) : null,
        error: () => null,
      ),
    );
  }

  Future<void> save({required bool submit}) async {
    if (state.busy) return;
    final errors = validateExpenseForm(
      state.values,
      forSubmit: submit,
      today: today,
      files: state.files,
      categories: state.categories.items.length,
      rateError: state.ratesError,
    );
    emit(state.copyWith(errors: errors, error: () => null));
    if (errors.isNotEmpty) return;
    emit(
      state.copyWith(
        saving: () => submit ? ExpenseSaving.submit : ExpenseSaving.draft,
      ),
    );
    final problem = await _store(submit: submit);
    _put(
      state.copyWith(
        saving: () => null,
        error: () => problem,
        done: problem == null,
      ),
    );
  }

  void _keep(Expense expense) {
    _id = expense.id;
    _put(state.copyWith(saved: expense, existing: expense.attachments));
  }

  Future<String?> _store({required bool submit}) async {
    final input = state.values.toInput();
    if (input != _stored) {
      final id = _id;
      final result = id == null
          ? await _repository.create(input)
          : await _repository.update(id, input);
      final problem = result.fold<String?>((f) => f.message, (expense) {
        _stored = input;
        _keep(expense);
        return null;
      });
      if (problem != null) return problem;
    }
    for (final kind in const [
      ExpenseFileKind.document,
      ExpenseFileKind.receipt,
    ]) {
      final problem = await _upload(kind);
      if (problem != null) return problem;
    }
    if (!submit || state.saved?.status == ExpenseStatus.approved) return null;
    final sent = await _repository.submitAction(
      id: _id!,
      action: ExpenseAction.submit,
    );
    return sent.fold(
      (f) => 'Заявка сохранена, но отправить не удалось: ${f.message}',
      (expense) {
        _keep(expense);
        return null;
      },
    );
  }

  Future<String?> _upload(ExpenseFileKind kind) async {
    final receipt = kind == ExpenseFileKind.receipt;
    for (final file in receipt ? state.receipts : state.documents) {
      final result = await _repository.uploadAttachment(
        id: _id!,
        filePath: file.path,
        fileName: file.name,
        kind: kind,
      );
      final problem = result.fold<String?>(
        (f) =>
            'Заявка сохранена, но файл «${file.name}» не загрузился: '
            '${f.message}',
        (expense) {
          _keep(expense);
          _put(
            state.copyWith(
              documents: receipt ? null : ([...state.documents]..remove(file)),
              receipts: receipt ? ([...state.receipts]..remove(file)) : null,
            ),
          );
          return null;
        },
      );
      if (problem != null) return problem;
    }
    return null;
  }
}
