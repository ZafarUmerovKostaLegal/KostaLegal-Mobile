import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/domain/admin_logic.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../../contacts/domain/contacts_logic.dart';
import '../../../contacts/domain/contacts_models.dart';
import '../../domain/tt_projects_logic.dart';
import '../bloc/tt_project_form_cubit.dart';
import '../tt_invoice_ui.dart';

class ProjectMembersField extends StatelessWidget {
  const ProjectMembersField({super.key, required this.state});

  final TtProjectFormState state;

  Future<void> _add(BuildContext context) async {
    final cubit = context.read<TtProjectFormCubit>();
    final people = projectCandidates(state.people, {
      for (final member in state.members) member.id,
    });
    final picked = await showAppSheet<List<Colleague>>(
      context: context,
      expand: true,
      builder: (_) => _PeopleSheet(people),
    );
    if (picked != null && picked.isNotEmpty) await cubit.addMembers(picked);
  }

  Future<void> _open(BuildContext context, MemberEntry member) =>
      showAppSheet<void>(
        context: context,
        builder: (_) => BlocProvider.value(
          value: context.read<TtProjectFormCubit>(),
          child: _MemberSheet(member),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TtProjectFormCubit>();
    if (state.membersError case final error?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppErrorBanner(error, onRetry: cubit.loadMembers),
          const AppHint(
            'Состав проекта не загрузился, поэтому при сохранении '
            'он не изменится',
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final member in state.members)
          AppSheetAction(
            key: ValueKey('member-${member.id}'),
            icon: Icons.person_outline_rounded,
            leading: AppAvatar(
              initials: contactInitials(member.name),
              hue: contactHue(member.name),
              size: 34,
            ),
            label: member.name,
            hint: [
              if (!member.active) 'неактивен',
              if (isPartnerPosition(member.position))
                'Партнёр'
              else if (member.position.isNotEmpty)
                member.position,
            ].join(' · '),
            trailing: state.form.personalRates
                ? _rate(context, cubit, member)
                : null,
            onTap: () => _open(context, member),
          ),
        if (!state.hasPartner)
          const AppHint('В команде должен быть хотя бы один партнёр'),
        AppSheetAction(
          icon: Icons.person_add_alt_outlined,
          label: 'Добавить сотрудников',
          emphasize: true,
          onTap: () => _add(context),
        ),
      ],
    );
  }

  Widget _rate(
    BuildContext context,
    TtProjectFormCubit cubit,
    MemberEntry member,
  ) {
    if (member.rates == null && member.ratesError == null) {
      return const SizedBox.square(
        dimension: 18,
        child: AppSpinner(strokeWidth: 2),
      );
    }
    final amount = cubit.amountOf(member);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 130),
      child: Text(
        amount == null
            ? 'Нет ставки'
            : formatMoney(amount, state.form.currency),
        textAlign: TextAlign.end,
        style: adminTitleStyle(context).copyWith(
          fontSize: 13,
          color: amount == null
              ? context.readableInk(adminDanger)
              : member.typed != null
              ? Theme.of(context).colorScheme.primary
              : null,
        ),
      ),
    );
  }
}

class _MemberSheet extends StatefulWidget {
  const _MemberSheet(this.member);

  final MemberEntry member;

  @override
  State<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends State<_MemberSheet> {
  late final _cubit = context.read<TtProjectFormCubit>();
  late final _amount = TextEditingController(
    text: amountText(_cubit.amountOf(widget.member)),
  );
  late String? _from = widget.member.from;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final today = DateTime.parse(_cubit.today);
    final date = await showAppDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_from ?? '') ?? today,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 20),
      helpText: 'С какого дня новая ставка',
    );
    if (date != null && mounted) setState(() => _from = toIsoDay(date));
  }

  void _apply() {
    final amount = parseAmount(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Введите ставку больше нуля');
      return;
    }
    final changed = amount != _cubit.savedAmount(widget.member);
    _cubit.setRate(
      widget.member.id,
      changed ? amount : null,
      changed ? _from : null,
    );
    Navigator.pop(context);
  }

  void _remove() {
    _cubit.removeMember(widget.member.id);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = _cubit.state;
    final member = widget.member;
    final personal = state.form.personalRates;
    final existing = state.savedIds.contains(member.id);
    final saved = _cubit.rateOf(member);
    return AppSheetLayout(
      bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      header: AppSheetHeader(
        icon: Icons.person_outline_rounded,
        caption: member.position.isEmpty ? 'Сотрудник' : member.position,
        title: member.name,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) AppErrorBanner(_error!),
          if (personal && member.ratesError != null)
            AppErrorBanner('Ставки не загрузились: ${member.ratesError}'),
          if (!personal)
            Text(
              state.form.type.usesRates
                  ? 'В проекте одна ставка на всех, личная здесь не нужна.'
                  : 'Часы проекта не оплачиваются, ставка не нужна.',
              style: adminNoteStyle(context),
            )
          else ...[
            AppLabeledField(
              label: 'Ставка в час, ${state.form.currency}',
              required: true,
              child: AppTextField(
                key: const ValueKey('member-rate'),
                controller: _amount,
                hint: '0',
                keyboard: ttMoneyKeyboard,
                capitalize: false,
                maxLength: 15,
              ),
            ),
            if (saved != null)
              AppHint(
                switch (saved.source) {
                      RateSource.project => 'Сейчас в проекте',
                      RateSource.common => 'Общая ставка сотрудника',
                      RateSource.other => 'Ставка из другого проекта',
                    } +
                    ': ${formatMoney(saved.rate.amount, saved.rate.currency)}',
              ),
            if (existing) ...[
              const SizedBox(height: 8),
              AppLabeledField(
                label: 'Новая ставка действует',
                child: AppPickerField(
                  value: _from == null ? null : 'с ${formatDay(_from!)}',
                  placeholder: 'За всё время текущей ставки',
                  icon: Icons.calendar_today_rounded,
                  onTap: _pickDay,
                  onClear: () => setState(() => _from = null),
                ),
              ),
              const AppHint('Без даты сумма изменится и у уже учтённых часов'),
            ],
          ],
          const SizedBox(height: 8),
          AppSheetAction(
            icon: Icons.person_remove_outlined,
            label: 'Убрать из проекта',
            danger: true,
            onTap: _remove,
          ),
        ],
      ),
      footer: personal
          ? AppSheetFooterButtons(primaryLabel: 'Готово', onPrimary: _apply)
          : const AppSheetCancelButton(label: 'Закрыть'),
    );
  }
}

class _PeopleSheet extends StatefulWidget {
  const _PeopleSheet(this.people);

  final List<Colleague> people;

  @override
  State<_PeopleSheet> createState() => _PeopleSheetState();
}

class _PeopleSheetState extends State<_PeopleSheet> {
  final _search = TextEditingController();
  final _picked = <int>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final people = searchCandidates(widget.people, _search.text);
    return AppSheetLayout(
      scrollable: false,
      bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      header: const AppSheetHeader(
        icon: Icons.person_add_alt_outlined,
        title: 'Сотрудники',
      ),
      body: Column(
        children: [
          AppSearchField(
            controller: _search,
            hint: 'Имя или должность',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: people.isEmpty
                ? const Center(child: AppHint('Никого не нашли'))
                : ListView.builder(
                    itemCount: people.length,
                    itemBuilder: (_, index) {
                      final person = people[index];
                      final selected = _picked.contains(person.id);
                      return AppSheetAction(
                        icon: Icons.person_outline_rounded,
                        label: person.name.isEmpty ? person.email : person.name,
                        hint: person.position,
                        selected: selected,
                        trailing: selected ? null : const SizedBox.shrink(),
                        onTap: () => setState(
                          () => selected
                              ? _picked.remove(person.id)
                              : _picked.add(person.id),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: _picked.isEmpty
            ? 'Добавить'
            : 'Добавить · ${_picked.length}',
        onPrimary: () => Navigator.pop(context, [
          for (final person in widget.people)
            if (_picked.contains(person.id)) person,
        ]),
      ),
    );
  }
}

Future<Set<String>?> pickProjectTasks(
  BuildContext context,
  Set<String> selected,
) => showAppSheet<Set<String>>(
  context: context,
  expand: true,
  builder: (_) => _TasksSheet(selected),
);

class _TasksSheet extends StatefulWidget {
  const _TasksSheet(this.selected);

  final Set<String> selected;

  @override
  State<_TasksSheet> createState() => _TasksSheetState();
}

class _TasksSheetState extends State<_TasksSheet> {
  late final _selected = {...widget.selected};

  Widget _task(String name) => CheckboxListTile.adaptive(
    value: _selected.contains(name),
    onChanged: (value) => setState(
      () => value == true ? _selected.add(name) : _selected.remove(name),
    ),
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    title: Text(name, style: adminTitleStyle(context).copyWith(fontSize: 14)),
  );

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: const AppSheetHeader(
      icon: Icons.checklist_rounded,
      title: 'Задачи проекта',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(
          onPressed: () => setState(() {
            if (_selected.length == defaultProjectTasks.length) {
              _selected.clear();
            } else {
              _selected.addAll(defaultProjectTasks);
            }
          }),
          child: Text(
            _selected.length == defaultProjectTasks.length
                ? 'Снять все'
                : 'Выбрать все',
          ),
        ),
        const AppSectionTitle('Оплачиваемые'),
        ...billableProjectTasks.map(_task),
        const SizedBox(height: 8),
        const AppSectionTitle('Не оплачиваемые'),
        ...nonBillableProjectTasks.map(_task),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Готово',
      onPrimary: () => Navigator.pop(context, _selected),
    ),
  );
}
