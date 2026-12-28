import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/adaptive_controls.dart';
import '../../../core/widgets/adaptive_pickers.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_sheet.dart';
import '../domain/santa_models.dart';
import 'santa_cubits.dart';

class SantaAdminView extends StatefulWidget {
  const SantaAdminView({super.key});

  @override
  State<SantaAdminView> createState() => _SantaAdminViewState();
}

class _SantaAdminViewState extends State<SantaAdminView> {
  final _title = TextEditingController();
  final _budget = TextEditingController();
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _sync(context.read<SantaAdminCubit>().state);
  }

  @override
  void dispose() {
    _title.dispose();
    _budget.dispose();
    _search.dispose();
    super.dispose();
  }

  void _sync(SantaAdminState state) {
    if (_title.text != state.draft.title) _title.text = state.draft.title;
    if (_budget.text != state.draft.budget) _budget.text = state.draft.budget;
  }

  Future<void> _pickDate(SantaAdminCubit cubit) async {
    final now = DateTime.now();
    final date = await showAppDatePicker(
      context: context,
      initialDate: cubit.state.draft.exchangeOn ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (date != null) cubit.edit(exchangeOn: date);
  }

  Future<bool> _confirm(
    String title,
    String message,
    String label, {
    bool danger = false,
  }) => showAppConfirmSheet(
    context: context,
    icon: Icons.groups_outlined,
    caption: 'Тайный Санта',
    title: title,
    message: message,
    confirmLabel: label,
    danger: danger,
  );

  Future<void> _save(SantaAdminCubit cubit) async {
    final added = cubit.state.added;
    if (added > 0 &&
        !await _confirm(
          'Добавить в игру: $added?',
          'Новые игроки встанут в общий круг, пары тех, кто уже узнал '
              'получателя, не изменятся.',
          'Добавить',
        )) {
      return;
    }
    await cubit.save();
  }

  Future<void> _draw(SantaAdminCubit cubit) async {
    if (await _confirm(
      'Провести жеребьёвку?',
      'Участников: ${cubit.state.picked.length}. После этого состав нельзя '
          'уменьшить без сброса.',
      'Провести',
    )) {
      await cubit.draw();
    }
  }

  Future<void> _reset(SantaAdminCubit cubit) async {
    if (await _confirm(
      'Сбросить жеребьёвку?',
      'Все пары будут удалены, участникам придётся узнавать подопечных '
          'заново.',
      'Сбросить',
      danger: true,
    )) {
      await cubit.reset();
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<SantaAdminCubit, SantaAdminState>(
        listener: (_, state) => _sync(state),
        builder: (context, state) {
          final cubit = context.read<SantaAdminCubit>();
          final admin = state.admin;
          if (admin == null) {
            return state.message == null
                ? const Center(child: AppSpinner())
                : Padding(
                    padding: const EdgeInsets.all(16),
                    child: AppErrorBanner(state.message!, onRetry: cubit.load),
                  );
          }
          final people = state.search(_search.text);
          return CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                sliver: SliverList.list(children: _form(cubit, state, admin)),
              ),
              if (people.isEmpty)
                const SliverPadding(
                  padding: EdgeInsets.all(24),
                  sliver: SliverToBoxAdapter(
                    child: AppHint('Сотрудники не найдены'),
                  ),
                ),
              SliverList.builder(
                itemCount: people.length,
                itemBuilder: (context, index) {
                  final person = people[index];
                  final locked = state.locked.contains(person.id);
                  return Material(
                    type: MaterialType.transparency,
                    child: CheckboxListTile.adaptive(
                      value: state.picked.contains(person.id),
                      onChanged: locked || state.busy
                          ? null
                          : (_) => cubit.toggle(person),
                      title: Text(person.name),
                      subtitle: person.position.isEmpty
                          ? null
                          : Text(person.position),
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                    ),
                  );
                },
              ),
              SliverToBoxAdapter(child: _actions(cubit, state)),
            ],
          );
        },
      );

  List<Widget> _form(
    SantaAdminCubit cubit,
    SantaAdminState state,
    SantaAdmin admin,
  ) {
    final draft = state.draft;
    return [
      AppTag(
        label: state.drawn
            ? 'Жеребьёвка проведена · узнали ${admin.revealed} из '
                  '${admin.participants.length}'
            : 'Жеребьёвка не проведена',
        color: state.drawn ? const Color(0xFF1F7A4D) : const Color(0xFF9A6A14),
      ),
      const SizedBox(height: 14),
      AppLabeledField(
        label: 'Название',
        child: AppTextField(
          controller: _title,
          hint: 'Тайный Санта',
          maxLength: santaTitleLimit,
          onChanged: (value) => cubit.edit(title: value),
        ),
      ),
      AppLabeledField(
        label: 'Бюджет подарка',
        child: AppTextField(
          controller: _budget,
          hint: '300 000 сум',
          maxLength: santaBudgetLimit,
          onChanged: (value) => cubit.edit(budget: value),
          formatters: [
            TextInputFormatter.withFunction((_, next) {
              final text = santaBudgetText(next.text);
              return text == next.text
                  ? next
                  : TextEditingValue(
                      text: text,
                      selection: TextSelection.collapsed(offset: text.length),
                    );
            }),
          ],
        ),
      ),
      AppLabeledField(
        label: 'Дата обмена',
        child: AppPickerField(
          value: draft.exchangeOn == null
              ? null
              : DateFormat('d MMMM yyyy', 'ru').format(draft.exchangeOn!),
          placeholder: 'Не выбрана',
          icon: Icons.calendar_today_outlined,
          onTap: () => _pickDate(cubit),
          onClear: draft.exchangeOn == null ? null : cubit.clearDate,
        ),
      ),
      AppSectionTitle('Участники: ${state.picked.length}'),
      if (state.drawn)
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: AppHint(
            'Жеребьёвка проведена: текущих участников убрать нельзя, но можно '
            'добавить новых — отметьте их и сохраните.',
          ),
        ),
      AppSearchField(
        controller: _search,
        hint: 'Поиск сотрудника',
        onChanged: (_) => setState(() {}),
      ),
      if (!state.drawn)
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () => cubit.pickAll(state.search(_search.text)),
              child: const Text('Выбрать найденных'),
            ),
            TextButton(
              onPressed: state.picked.isEmpty ? null : cubit.clear,
              child: const Text('Снять всех'),
            ),
          ],
        ),
    ];
  }

  Widget _actions(SantaAdminCubit cubit, SantaAdminState state) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.message case final message?) ...[
          AppHint(message, error: state.failed),
          const SizedBox(height: 10),
        ],
        FilledButton(
          onPressed: state.busy ? null : () => _save(cubit),
          style: appButtonStyle,
          child: state.busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: AppSpinner(strokeWidth: 2),
                )
              : const Text('Сохранить'),
        ),
        const SizedBox(height: 10),
        if (state.drawn)
          OutlinedButton.icon(
            onPressed: state.busy ? null : () => _reset(cubit),
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const AppIcon(Icons.restart_alt_rounded, size: 20),
            label: const Text('Сбросить жеребьёвку'),
          )
        else ...[
          OutlinedButton(
            onPressed: state.canDraw ? () => _draw(cubit) : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text('Провести жеребьёвку'),
          ),
          if (state.picked.length < santaMinPeople)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: AppHint('Нужно минимум 3 участника'),
            ),
        ],
      ],
    ),
  );
}
