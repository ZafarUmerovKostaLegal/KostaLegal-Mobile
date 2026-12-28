import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/text/keyboard_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/entities/vacation_schedule_models.dart';
import '../../domain/utils/vacation_access.dart';
import '../../domain/utils/vacation_logic.dart';
import '../../domain/utils/vacation_staff.dart';
import '../bloc/vacation_cubit.dart';
import '../vacation_ui.dart';

Future<bool?> showLeaveRequestForm(
  BuildContext context, {
  String? kind,
  DateTimeRange? initialRange,
}) {
  final cubit = context.read<VacationCubit>();
  return showAppSheet<bool>(
    context: context,
    expand: true,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: LeaveRequestForm(initialKind: kind, initialRange: initialRange),
    ),
  );
}

class LeaveRequestForm extends StatefulWidget {
  const LeaveRequestForm({super.key, this.initialKind, this.initialRange});

  final String? initialKind;
  final DateTimeRange? initialRange;

  @override
  State<LeaveRequestForm> createState() => _LeaveRequestFormState();
}

class _LeaveRequestFormState extends State<LeaveRequestForm> {
  late String _kind;
  String? _from;
  String? _to;
  VacationPartner? _partner;
  LeaveBalance? _balance;
  List<VacationPartner> _partners = const [];
  bool _partnersLoading = true;
  String? _partnersError;
  bool _sending = false;
  bool _tried = false;
  String? _serverError;
  final _comment = TextEditingController();
  bool _forStaff = false;
  StaffOption? _employee;
  List<StaffOption>? _staff;
  String? _staffError;
  String? _overlap;
  int _checks = 0;
  (int?, int)? _balanceKey;

  VacationViewer get _viewer => _cubit.state.viewer;
  bool get _anyLength => _forStaff && canFileAnyLength(_viewer);
  bool get _employeeMissing => _forStaff && _employee == null;

  VacationCubit get _cubit => context.read<VacationCubit>();

  @override
  void initState() {
    super.initState();
    final s = _cubit.state;
    _kind = widget.initialKind ?? s.kinds.first.kind;
    _balance = s.balance;
    if (s.balance case final balance?) _balanceKey = (null, balance.year);
    if (widget.initialRange != null) {
      _from = vacationYmd(widget.initialRange!.start);
      _to = vacationYmd(widget.initialRange!.end);
      _syncBalance();
    }
    _loadPartners();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _loadPartners() async {
    try {
      final list = await _cubit.ensurePartners();
      if (!mounted) return;
      final lastId = _cubit.state.own
          .map((r) => r.partnerUserId)
          .whereType<int>()
          .firstOrNull;
      setState(() {
        _partners = list;
        _partnersLoading = false;
        _partner ??= list.where((p) => p.userId == lastId).firstOrNull;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _partnersLoading = false;
        _partnersError = e.toString();
      });
    }
  }

  Future<void> _syncBalance() async {
    final check = ++_checks;
    final from = _from;
    final to = _to;
    final employeeId = _forStaff ? _employee?.userId : null;
    final year = from == null
        ? vacationParseYmd(_cubit.state.today).year
        : vacationParseYmd(from).year;
    final key = _employeeMissing ? null : (employeeId, year);
    setState(() {
      _overlap = null;
      if (key != _balanceKey) _balance = null;
      _balanceKey = key;
    });
    if (key == null) return;
    final (balance, overlap) = await (
      _cubit.balanceFor(year, employeeId: employeeId),
      from == null || to == null
          ? Future<String?>.value()
          : _cubit.overlapWarning(from, to, employeeId: employeeId),
    ).wait;
    if (!mounted || check != _checks) return;
    setState(() {
      _balance = balance;
      _overlap = overlap;
    });
  }

  Future<void> _loadStaff() async {
    setState(() => _staffError = null);
    try {
      final staff = await _cubit.staff();
      if (mounted) setState(() => _staff = staff);
    } catch (e) {
      if (mounted) {
        setState(() => _staffError = 'Не удалось загрузить сотрудников');
      }
    }
  }

  void _setForStaff(bool value) {
    if (value == _forStaff) return;
    setState(() {
      _forStaff = value;
      _serverError = null;
    });
    if (value && _staff == null) _loadStaff();
    _syncBalance();
  }

  Future<void> _pickEmployee() async {
    final staff = _staff;
    if (staff == null) {
      if (_staffError != null) await _loadStaff();
      return;
    }
    final picked = await showAppSearchSheet<StaffOption>(
      context: context,
      title: 'Сотрудник',
      icon: Icons.person_outline_rounded,
      searchHint: 'Имя или должность',
      emptyText: 'Никого не нашли',
      search: (query) => [
        for (final option in staff)
          if (matchesStaffQuery(query, [option.name, option.position])) option,
      ],
      itemBuilder: (context, option, onTap) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: VacationAvatar(name: option.name),
        title: Text(option.name),
        subtitle: option.position == null ? null : Text(option.position!),
        onTap: onTap,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _employee = picked;
      _serverError = null;
    });
    _syncBalance();
  }

  Future<void> _pickDates() async {
    final now = vacationParseYmd(_cubit.state.today);
    final range = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDateRange: _from == null
          ? null
          : DateTimeRange(
              start: vacationParseYmd(_from!),
              end: vacationParseYmd(_to!),
            ),
      helpText: 'Период отсутствия',
      saveText: 'Готово',
    );
    if (range == null || !mounted) return;
    setState(() {
      _from = vacationYmd(range.start);
      _to = vacationYmd(range.end);
      _serverError = null;
    });
    _syncBalance();
  }

  Future<void> _pickPartner() async {
    final picked = await showAppSheet<VacationPartner>(
      context: context,
      expand: true,
      builder: (_) => _PartnerPicker(partners: _partners, selected: _partner),
    );
    if (picked != null && mounted) setState(() => _partner = picked);
  }

  String? get _validation => validateLeaveDraft(
    kind: _kind,
    dateFrom: _from,
    dateTo: _to,
    partnerUserId: _partner?.userId,
    balance: _balance,
    anyLength: _anyLength,
    employeeMissing: _employeeMissing,
  );

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (_validation != null) return;
    setState(() {
      _sending = true;
      _serverError = null;
    });
    final error = await _cubit.submit(
      LeaveRequestDraft(
        kind: _kind,
        dateFrom: _from!,
        dateTo: _to!,
        partnerUserId: _partner!.userId,
        reason: _comment.text,
        employeeUserId: _forStaff ? _employee?.userId : null,
        employeeName: _forStaff ? _employee?.name : null,
      ),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _sending = false;
        _serverError = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<VacationCubit>().state;
    final scheme = Theme.of(context).colorScheme;
    final days = _from == null ? 0 : leaveDaysInclusive(_from!, _to!);
    final error = _validation;
    final shownError =
        _serverError ??
        (error != null &&
                (_tried ||
                    (_from != null &&
                        error !=
                            'Выберите курирующего партнёра для согласования.'))
            ? error
            : null);

    return AppSheetLayout(
      header: const AppSheetHeader(
        icon: Icons.beach_access_outlined,
        caption: 'График отпусков',
        title: 'Новая заявка',
        subtitle:
            'Партнёр получит заявку на согласование, после утверждения дни '
            'появятся в графике.',
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canFileForStaff(state.viewer)) ...[
            _staffSection(state.viewer),
            const SizedBox(height: 18),
          ],
          const _Label('Вид отсутствия'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in state.kinds)
                _KindChip(
                  kind: k,
                  selected: k.kind == _kind,
                  onTap: () => setState(() {
                    _kind = k.kind;
                    _serverError = null;
                  }),
                ),
            ],
          ),
          if (leaveKindDescription(_kind).isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              leaveKindDescription(_kind),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 18),
          const _Label('Период'),
          _PickerTile(
            icon: Icons.date_range_rounded,
            title: _from == null
                ? 'Выберите даты'
                : formatVacationRange(_from!, _to!),
            subtitle: _from == null
                ? 'Календарные дни, включая выходные'
                : daysWord(days),
            placeholder: _from == null,
            onTap: _pickDates,
          ),
          if (_from != null) ...[
            const SizedBox(height: 8),
            _Overlap(byDate: state.absenceIndex, from: _from!, to: _to!),
          ],
          if (_kind == 'annual_vacation' && _overlap != null) ...[
            const SizedBox(height: 8),
            _TeamWarning(_overlap!),
          ],
          if (_kind == 'annual_vacation' && _balance != null) ...[
            const SizedBox(height: 12),
            _BalanceHint(balance: _balance!, days: days, anyLength: _anyLength),
          ],
          const SizedBox(height: 18),
          const _Label('Согласующий партнёр'),
          if (_partnersLoading)
            const _PickerTile(
              icon: Icons.verified_user_outlined,
              title: 'Загрузка партнёров…',
              placeholder: true,
            )
          else if (_partnersError != null)
            _PickerTile(
              icon: Icons.error_outline_rounded,
              title: 'Не удалось загрузить партнёров',
              subtitle: 'Нажмите, чтобы повторить',
              placeholder: true,
              onTap: () {
                setState(() {
                  _partnersLoading = true;
                  _partnersError = null;
                });
                _loadPartners();
              },
            )
          else
            _PickerTile(
              icon: Icons.verified_user_outlined,
              title: _partner?.name ?? 'Выберите партнёра',
              subtitle: _partner?.position,
              placeholder: _partner == null,
              onTap: _pickPartner,
            ),
          if (_partner != null) ...[
            const SizedBox(height: 6),
            Text(
              isVacationManagingPartner(_partner!.email)
                  ? 'Вы выбрали управляющего партнёра — он утверждает '
                        'заявку сразу, без промежуточного согласования.'
                  : 'Если партнёр согласует, заявку финально утверждает '
                        'управляющий партнёр. Только после этого дни '
                        'появятся в графике.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ],
          const SizedBox(height: 18),
          const _Label('Комментарий'),
          TextField(
            controller: _comment,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Например, кому передать дела (необязательно)',
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: scheme.outlineVariant),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (shownError != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: scheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    shownError,
                    style: TextStyle(color: scheme.error, fontSize: 12.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          AppSheetFooterButtons(
            primaryLabel: days > 0
                ? 'Отправить · ${daysWord(days)}'
                : 'Отправить на согласование',
            onPrimary: _submit,
            busy: _sending,
            primaryFlex: 2,
          ),
        ],
      ),
    );
  }
}

extension on _LeaveRequestFormState {
  Widget _staffSection(VacationViewer viewer) {
    final anyone = canFileForAny(viewer);
    final staff = _staff;
    final empty = staff != null && staff.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSegmentedControl<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Моя заявка')),
            ButtonSegment(value: true, label: Text('За сотрудника')),
          ],
          selected: {_forStaff},
          showSelectedIcon: false,
          onSelectionChanged: (value) => _setForStaff(value.first),
        ),
        if (_forStaff) ...[
          const SizedBox(height: 12),
          _PickerTile(
            icon: _staffError == null
                ? Icons.person_outline_rounded
                : Icons.error_outline_rounded,
            title:
                _staffError ??
                _employee?.name ??
                (staff == null
                    ? 'Загрузка сотрудников…'
                    : empty
                    ? 'Нет доступных сотрудников'
                    : 'Выберите сотрудника'),
            subtitle: _staffError == null
                ? _employee?.position
                : 'Нажмите, чтобы повторить',
            placeholder: _employee == null,
            onTap: _staffError == null && (staff == null || empty)
                ? null
                : _pickEmployee,
          ),
          const SizedBox(height: 6),
          AppHint(
            anyone
                ? 'Заявка уйдёт партнёру от имени сотрудника, в ней будет '
                      'отмечено, что подали вы. Отозвать её смогут сотрудник, '
                      'вы и другие ответственные за график.'
                : 'Можно подать за сотрудника без учётной записи. Заявка уйдёт '
                      'партнёру от его имени, в ней будет отмечено, что подали '
                      'вы.${empty ? ' Такого сотрудника добавляют в «Учёте времени».' : ''}',
          ),
        ],
      ],
    );
  }
}

class _TeamWarning extends StatelessWidget {
  const _TeamWarning(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = toneColor(LeaveTone.pending);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: vacationSoft(context, color),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(
            Icons.warning_amber_rounded,
            size: 18,
            color: context.readableInk(color),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}

class _KindChip extends StatelessWidget {
  const _KindChip({
    required this.kind,
    required this.selected,
    required this.onTap,
  });

  final LeaveKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final key = absenceKeyOf(kind.kind, kind.code);
    final color = absenceColor(key);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? vacationSoft(context, color)
          : scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? color : scheme.outlineVariant,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(absenceIcon(key), size: 18, color: color),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  kind.kind == 'day_off' ? 'Неоплачиваемый отпуск' : kind.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.placeholder = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool placeholder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return VacationCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          AppIcon(icon, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: placeholder
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  ),
              ],
            ),
          ),
          if (onTap != null)
            AppIcon(Icons.chevron_right_rounded, color: scheme.outline),
        ],
      ),
    );
  }
}

class _BalanceHint extends StatelessWidget {
  const _BalanceHint({
    required this.balance,
    required this.days,
    required this.anyLength,
  });

  final LeaveBalance balance;
  final int days;
  final bool anyLength;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final after = balance.remainingDays - days;
    final ok = after >= 0;
    final color = ok ? scheme.primary : scheme.error;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: vacationSoft(context, color),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(
                Icons.account_balance_wallet_outlined,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  days == 0
                      ? 'Доступно ${balance.remainingDays} из '
                            '${balance.entitledDays} дн. на ${balance.year} год'
                      : ok
                      ? 'После заявки останется $after из '
                            '${balance.entitledDays} дн.'
                      : 'Не хватает ${-after} дн.: доступно '
                            '${balance.remainingDays}',
                  style: TextStyle(fontWeight: FontWeight.w600, color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            annualRuleHint(balance, anyLength: anyLength),
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
          if (balance.pendingDays > 0) ...[
            const SizedBox(height: 4),
            Text(
              'В ожидании согласования: ${balance.pendingDays} дн. '
              '(уже учтены в остатке).',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class _Overlap extends StatelessWidget {
  const _Overlap({required this.byDate, required this.from, required this.to});

  final Map<String, List<AbsenceDay>> byDate;
  final String from;
  final String to;

  @override
  Widget build(BuildContext context) {
    final names = <int, String>{};
    var d = vacationParseYmd(from);
    final end = vacationParseYmd(to);
    while (!d.isAfter(end)) {
      for (final a in byDate[vacationYmd(d)] ?? const <AbsenceDay>[]) {
        names[a.employeeId] = a.name;
      }
      d = DateTime(d.year, d.month, d.day + 1);
    }
    final scheme = Theme.of(context).colorScheme;
    if (names.isEmpty) {
      return Row(
        children: [
          AppIcon(
            Icons.groups_outlined,
            size: 16,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'В эти даты по графику никто не отсутствует',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
          ),
        ],
      );
    }
    final list = names.values.toList()..sort();
    final shown = list.take(3).join(', ');
    final rest = list.length - 3;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIcon(
          Icons.groups_outlined,
          size: 16,
          color: toneColor(LeaveTone.pending),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'В эти даты отсутствуют ${list.length} '
            '${vacationPlural(list.length, 'коллега', 'коллеги', 'коллег')}: '
            '$shown${rest > 0 ? ' и ещё $rest' : ''}',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
          ),
        ),
      ],
    );
  }
}

class _PartnerPicker extends StatefulWidget {
  const _PartnerPicker({required this.partners, this.selected});

  final List<VacationPartner> partners;
  final VacationPartner? selected;

  @override
  State<_PartnerPicker> createState() => _PartnerPickerState();
}

class _PartnerPickerState extends State<_PartnerPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final variants = searchVariants(_query);
    final list = [
      for (final p in widget.partners)
        if (matchesSearch('${p.name} ${p.email ?? ''}', variants)) p,
    ];
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.supervisor_account_outlined,
        caption: 'Согласование',
        title: 'Курирующий партнёр',
        subtitle: widget.selected?.name ?? 'Выберите партнёра',
      ),
      scrollable: false,
      bodyPadding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
      footer: const AppSheetCancelButton(),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Поиск партнёра',
                prefixIcon: const AppIcon(Icons.search_rounded),
                filled: true,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const VacationMessage(
                    icon: Icons.person_search_outlined,
                    title: 'Никого не нашли',
                  )
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final p = list[i];
                      final managing = isVacationManagingPartner(p.email);
                      return ListTile(
                        leading: VacationAvatar(name: p.name),
                        title: Text(p.name),
                        subtitle: Text(
                          managing
                              ? 'Управляющий партнёр'
                              : p.position ?? p.email ?? 'Партнёр',
                        ),
                        trailing: p.userId == widget.selected?.userId
                            ? AppIcon(
                                Icons.check_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : null,
                        onTap: () => Navigator.of(context).pop(p),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
