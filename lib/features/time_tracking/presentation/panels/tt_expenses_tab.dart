import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/router/app_routes.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../expenses/domain/entities/expense.dart';
import '../../../expenses/domain/repositories/expenses_repository.dart';
import '../../../expenses/presentation/expense_ui.dart';
import '../../domain/entities/timesheet_project_option.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../../domain/tt_expense_journal.dart';
import '../../time_tracking_composition.dart';
import '../widgets/tt_client_expense_sheet.dart';
import '../widgets/tt_searchable_select.dart';

String? _lastJournalProjectId;

class TtExpensesTab extends StatefulWidget {
  const TtExpensesTab({super.key, this.expenses, this.tracking});

  final ExpensesRepository? expenses;
  final TimeTrackingRepository? tracking;

  @override
  State<TtExpensesTab> createState() => _TtExpensesTabState();
}

class _TtExpensesTabState extends State<TtExpensesTab> {
  late final ExpensesRepository _expenses =
      widget.expenses ?? TimeTrackingRouteDependencies.of(context).expenses;
  late final TimeTrackingRepository _tracking =
      widget.tracking ?? TimeTrackingRouteDependencies.of(context).tracking;

  List<TimesheetProjectOption> _projects = const [];
  bool _projectsLoading = true;
  String? _projectsError;
  String _projectId = '';
  List<Expense> _items = const [];
  bool _listLoading = false;
  String? _listError;
  final _collapsed = <String>{};
  int _version = 0;

  TimesheetProjectOption? get _project =>
      _projects.where((p) => p.id == _projectId).firstOrNull;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProjects());
  }

  int? get _userId {
    final auth = context.read<AuthBloc>().state;
    return auth is AuthAuthenticated ? auth.user.id : null;
  }

  Future<void> _loadProjects() async {
    final uid = _userId;
    if (uid == null) return;
    setState(() {
      _projectsLoading = true;
      _projectsError = null;
    });
    final res = await _tracking.loadTimesheetProjects(
      authUserId: uid,
      includeClosed: false,
    );
    if (!mounted) return;
    res.fold(
      (f) => setState(() {
        _projectsLoading = false;
        _projectsError = f.message;
      }),
      (list) {
        final opts = journalProjects(list);
        setState(() {
          _projects = opts;
          _projectsLoading = false;
          _projectId = pickJournalProject(
            opts,
            previous: _projectId.isNotEmpty
                ? _projectId
                : _lastJournalProjectId,
          );
        });
        _loadList();
      },
    );
  }

  Future<void> _loadList() async {
    final pid = _projectId;
    final v = ++_version;
    if (pid.isEmpty) {
      setState(() {
        _items = const [];
        _listLoading = false;
      });
      return;
    }
    _lastJournalProjectId = pid;
    setState(() {
      _listLoading = true;
      _listError = null;
    });
    final res = await _expenses.list(
      query: ExpensesListQuery(
        projectId: pid,
        limit: 200,
        sortBy: 'createdAt',
        sortOrder: 'desc',
      ),
    );
    if (!mounted || v != _version) return;
    res.fold(
      (f) {
        final forbidden = RegExp(
          r'403|forbidden|недостаточно|запрещ',
          caseSensitive: false,
        ).hasMatch(f.message);
        setState(() {
          _items = const [];
          _listLoading = false;
          _listError = forbidden
              ? '${f.message} (нет доступа к заявкам этого сотрудника — '
                    'проверьте общие проекты.)'
              : f.message;
        });
      },
      (items) => setState(() {
        _items = items.where((e) => e.projectId == pid).toList();
        _listLoading = false;
      }),
    );
  }

  Future<void> _add() async {
    final project = _project;
    if (project == null) return;
    final created = await showClientExpenseSheet(
      context,
      project: project,
      repository: _expenses,
    );
    if (created == true && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Расход сохранён')));
      _loadList();
    }
  }

  Future<void> _open(Expense e) async {
    await context.push(AppRoutes.expenseDetailPath(e.id));
    if (mounted) _loadList();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final project = _project;
    final canAdd = project != null && !_projectsLoading;
    final weeks = project == null
        ? const <JournalWeek>[]
        : groupJournalByWeek(_items, project.currency);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 420;
    final padX = compact ? 10.0 : 14.0;

    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Stack(
        children: [
          RefreshIndicator.adaptive(
            onRefresh: _projects.isEmpty ? _loadProjects : _loadList,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                padX,
                8,
                padX,
                76 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                _JournalHeader(
                  projects: _projects,
                  projectId: _projectId,
                  loading: _projectsLoading,
                  error: _projectsError,
                  compact: compact,
                  onSelect: (p) {
                    setState(() => _projectId = p.id);
                    _loadList();
                  },
                ),
                const SizedBox(height: 8),
                if (_listError != null)
                  _Banner(text: _listError!, color: scheme.error),
                if (_projectsLoading || _listLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: AppSpinner()),
                  )
                else if (project == null)
                  const _Empty(
                    icon: Icons.home_work_outlined,
                    title: 'Нет проекта для журнала',
                    text:
                        'Расходы здесь привязаны к проекту из вашего доступа в учёте '
                        'времени. Если список пуст, проверьте назначение проектов в '
                        'разделе «Проекты» или обратитесь к администратору.',
                  )
                else if (weeks.isEmpty && _listError == null)
                  const _Empty(
                    icon: Icons.description_outlined,
                    title: 'Пока нет расходов по этому проекту',
                    text:
                        'Здесь отображаются только заявки, привязанные к выбранному '
                        'проекту. Общий реестр заявок доступен в разделе «Расходы» '
                        'в меню, если у вас есть к нему доступ.',
                    hint:
                        'Нажмите «Добавить расход» — проект в заявке подставится '
                        'из выбранного выше.',
                  )
                else
                  for (final w in weeks)
                    _WeekCard(
                      week: w,
                      projectCurrency: project.currency,
                      collapsed: _collapsed.contains(w.key),
                      compact: compact,
                      onToggle: () => setState(() {
                        if (!_collapsed.remove(w.key)) _collapsed.add(w.key);
                      }),
                      onOpen: _open,
                    ),
              ],
            ),
          ),
          Positioned(
            right: padX,
            bottom: 12 + MediaQuery.paddingOf(context).bottom,
            child: AppFab(
              heroTag: 'tt_expenses_add_fab',
              onPressed: canAdd ? _add : null,
              tooltip: canAdd
                  ? 'Добавить расход'
                  : 'Сначала выберите проект с доступом',
              elevation: 2,
              highlightElevation: 4,
              backgroundColor: canAdd
                  ? scheme.primary
                  : scheme.primary.withValues(alpha: 0.4),
              foregroundColor: scheme.onPrimary,
              child: const AppIcon(Icons.add_rounded),
            ),
          ),
        ],
      ),
    );
  }
}

class _JournalHeader extends StatelessWidget {
  const _JournalHeader({
    required this.projects,
    required this.projectId,
    required this.loading,
    required this.error,
    required this.compact,
    required this.onSelect,
  });

  final List<TimesheetProjectOption> projects;
  final String projectId;
  final bool loading;
  final String? error;
  final bool compact;
  final ValueChanged<TimesheetProjectOption> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = projects.where((p) => p.id == projectId).firstOrNull;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              compact ? 10 : 12,
              8,
              compact ? 10 : 12,
              8,
            ),
            color: scheme.surfaceContainerLow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Журнал по проекту',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    height: 1.2,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                TtSearchableSelect<TimesheetProjectOption>(
                  items: projects,
                  value: projectId.isEmpty ? null : projectId,
                  enabled: !loading && projects.isNotEmpty,
                  valueOf: (p) => p.id,
                  labelOf: journalProjectLabel,
                  searchTextOf: (p) => '${p.name} ${p.clientName}',
                  groupOf: (p) => p.clientName,
                  onSelected: onSelect,
                  placeholder: loading
                      ? 'Загрузка проектов…'
                      : projects.isEmpty
                      ? 'Нет доступных проектов'
                      : 'Выберите проект',
                  emptyListText: 'Нет доступных проектов',
                  noMatchText: 'Проект не найден',
                ),
                const SizedBox(height: 6),
                Text(
                  selected == null
                      ? 'Заявки показываются по одному проекту.'
                      : 'Суммы в валюте проекта (${selected.currency}). Сумма в UZS вводится в форме.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    error!,
                    style: TextStyle(
                      color: scheme.error,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Color _journalColor(JournalStatus s) => switch (s) {
  JournalStatus.approved => const Color(0xFF16A34A),
  JournalStatus.pending => const Color(0xFFD97706),
  JournalStatus.rejected => const Color(0xFFDC2626),
};

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 10,
        fontWeight: FontWeight.w600,
        height: 1.2,
      ),
    ),
  );
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.week,
    required this.projectCurrency,
    required this.collapsed,
    required this.compact,
    required this.onToggle,
    required this.onOpen,
  });

  final JournalWeek week;
  final String projectCurrency;
  final bool collapsed;
  final bool compact;
  final VoidCallback onToggle;
  final ValueChanged<Expense> onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = formatJournalMoney(week.total, week.currency);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onToggle,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  compact ? 6 : 8,
                  7,
                  compact ? 8 : 10,
                  7,
                ),
                child: Row(
                  children: [
                    AnimatedRotation(
                      turns: collapsed ? -0.25 : 0,
                      duration: const Duration(milliseconds: 150),
                      child: AppIcon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(
                        formatJournalWeek(week.monday),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Pill(
                      journalStatusLabel(week.status),
                      _journalColor(week.status),
                    ),
                    if (collapsed) ...[
                      const SizedBox(width: 8),
                      Text(
                        total,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (!collapsed) ...[
              for (final e in week.items) ...[
                Divider(height: 1, color: scheme.outlineVariant),
                _ExpenseRow(
                  expense: e,
                  projectCurrency: projectCurrency,
                  compact: compact,
                  onTap: () => onOpen(e),
                ),
              ],
              Divider(height: 1, color: scheme.outlineVariant),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
                child: Row(
                  children: [
                    Text(
                      'Итого:',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      total,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({
    required this.expense,
    required this.projectCurrency,
    required this.compact,
    required this.onTap,
  });

  final Expense expense;
  final String projectCurrency;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final e = expense;
    final (weekday, day) = formatJournalDay(e.date ?? DateTime.now());
    final amount = journalAmountOf(e, projectCurrency);
    final muted = TextStyle(
      color: scheme.onSurfaceVariant,
      fontSize: 11,
      height: 1.25,
    );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(compact ? 8 : 10, 7, compact ? 8 : 10, 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: compact ? 42 : 48,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$weekday,', style: muted),
                  Text(
                    day,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      height: 1.2,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      height: 1.25,
                    ),
                  ),
                  if ((e.authorName ?? '').isNotEmpty)
                    Text(e.authorName!, style: muted),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _Pill(e.statusLabel, expenseStatusColor(e.status)),
                      if (e.isReimbursable)
                        _Pill('Оплачиваемая', scheme.primary),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: compact ? 96 : 128),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatJournalMoney(amount.amount, amount.currency),
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      height: 1.2,
                    ),
                  ),
                  if (amount.paidInUzs != null)
                    Text(
                      formatJournalMoney(amount.paidInUzs!, 'UZS'),
                      textAlign: TextAlign.end,
                      style: muted,
                    ),
                  if (e.attachmentsCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: AppIcon(
                        Icons.attach_file_rounded,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                        semanticLabel: 'Вложение',
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: color.withValues(alpha: 0.28)),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 12, height: 1.3),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.icon,
    required this.title,
    required this.text,
    this.hint,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
      child: Column(
        children: [
          AppIcon(icon, size: 32, color: scheme.outline),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              height: 1.25,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(
              hint!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 11.5,
                height: 1.3,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
