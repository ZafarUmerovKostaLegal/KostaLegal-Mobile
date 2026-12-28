import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/utils/vacation_access.dart';
import '../../domain/utils/vacation_logic.dart';
import '../bloc/vacation_cubit.dart';
import '../pages/vacation_analytics_page.dart';
import '../pages/vacation_staff_page.dart';
import '../vacation_policy.dart';
import '../vacation_ui.dart';
import 'leave_request_card.dart';
import 'leave_request_form.dart';
import 'leave_request_sheet.dart';
import 'vacation_calendar_tab.dart';

class VacationHomeTab extends StatelessWidget {
  const VacationHomeTab({super.key, required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<VacationCubit>().state;
    final cubit = context.read<VacationCubit>();
    final todayYear = vacationParseYmd(state.today).year;
    final nearest = nearestLeave(state.own, state.today);
    final awaitingMe = state.awaitingMe.length;
    final recent = state.mine.take(3).toList();

    return RefreshIndicator.adaptive(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          PageInsets.gutterOf(context),
          2,
          PageInsets.gutterOf(context),
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (awaitingMe > 0) ...[
            _InboxBanner(
              count: awaitingMe,
              onTap: () => cubit.selectTab(VacationTab.inbox),
            ),
            const SizedBox(height: 10),
          ],
          _BalanceCard(
            balance: state.balance,
            error: state.balanceError,
            onPlan: () =>
                showLeaveRequestForm(context, kind: 'annual_vacation'),
          ),
          VacationSectionTitle('Ближайшее отсутствие'),
          if (nearest == null)
            VacationCard(
              child: Row(
                children: [
                  AppIcon(
                    Icons.wb_sunny_outlined,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Запланированных отсутствий пока нет'),
                  ),
                ],
              ),
            )
          else
            _NearestCard(
              request: nearest,
              today: state.today,
              kinds: state.kinds,
              onTap: () =>
                  showLeaveRequestSheet(context, requestId: nearest.id),
            ),
          if (state.year == todayYear && state.absenceError == null) ...[
            VacationSectionTitle('Команда сегодня'),
            _TeamToday(
              people: state.absenceIndex[state.today] ?? const [],
              onTap: () => showAbsenceDaySheet(context, state.today),
            ),
          ],
          VacationSectionTitle(
            'Мои заявки',
            trailing: state.mine.length > recent.length
                ? TextButton(
                    onPressed: () => cubit.selectTab(VacationTab.requests),
                    child: Text('Все ${state.mine.length}'),
                  )
                : null,
          ),
          if (recent.isEmpty)
            const VacationMessage(
              icon: Icons.inbox_outlined,
              title: 'Заявок пока нет',
              text:
                  'Оформите отпуск, больничный или удалённую работу — '
                  'заявка уйдёт партнёру на согласование.',
            )
          else
            for (final r in recent) ...[
              LeaveRequestCard(
                request: r,
                currentYear: todayYear,
                kinds: state.kinds,
                showEmployee: !isOwnLeave(r, state.viewer),
                onTap: () => showLeaveRequestSheet(context, requestId: r.id),
              ),
              const SizedBox(height: 8),
            ],
          const SizedBox(height: 10),
          _EntryCard(
            icon: Icons.insights_outlined,
            title: 'Анализ отпусков',
            text: 'Нагрузка по командам, конфликты и свободные недели',
            onTap: () => openVacationAnalytics(context),
          ),
          if (canManageSchedule(state.viewer)) ...[
            const SizedBox(height: 8),
            _EntryCard(
              icon: Icons.groups_outlined,
              title: 'Сотрудники графика',
              text: 'Карточки, подписанные заявления, скрытые сотрудники',
              onTap: () => openVacationStaff(context),
            ),
          ],
          const SizedBox(height: 8),
          _EntryCard(
            icon: Icons.menu_book_outlined,
            title: 'Порядок предоставления отпусков',
            text: '21 день · две части 14 + 7 · заявка до 1 декабря',
            onTap: () => showVacationPolicySheet(context),
          ),
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.icon,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => VacationCard(
    onTap: onTap,
    child: Row(
      children: [
        AppIcon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(text, style: const TextStyle(fontSize: 12.5)),
            ],
          ),
        ),
        const AppIcon(Icons.chevron_right_rounded),
      ],
    ),
  );
}

class _InboxBanner extends StatelessWidget {
  const _InboxBanner({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = toneColor(LeaveTone.pending);
    return VacationCard(
      color: vacationSoft(context, color),
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          AppIcon(Icons.how_to_reg_outlined, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$count ${vacationPlural(count, 'заявка ждёт', 'заявки ждут', 'заявок ждут')} '
              'вашего решения',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          AppIcon(Icons.chevron_right_rounded, color: color),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.balance,
    required this.error,
    required this.onPlan,
  });

  final LeaveBalance? balance;
  final String? error;
  final VoidCallback onPlan;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final b = balance;
    final violet = absenceColor(AbsenceKey.annual);
    final pending = toneColor(LeaveTone.pending);

    Widget meter() {
      final total = b!.entitledDays <= 0 ? 1 : b.entitledDays;
      final used = b.usedDays.clamp(0, total);
      final pend = b.pendingDays.clamp(0, total - used);
      final rest = (total - used - pend).clamp(0, total);
      return ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: SizedBox(
          height: 8,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (used > 0)
                Expanded(
                  flex: used,
                  child: ColoredBox(color: violet),
                ),
              if (pend > 0)
                Expanded(
                  flex: pend,
                  child: ColoredBox(color: pending),
                ),
              if (rest > 0)
                Expanded(
                  flex: rest,
                  child: ColoredBox(color: scheme.surfaceContainerHighest),
                ),
            ],
          ),
        ),
      );
    }

    return VacationCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            b == null ? 'Ежегодный отпуск' : 'Доступно на ${b.year} год',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          if (b == null)
            Text(
              error ?? 'Остаток не загружен',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            )
          else ...[
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${b.remainingDays}',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  TextSpan(
                    text:
                        '  ${vacationPlural(b.remainingDays, 'день', 'дня', 'дней')}'
                        ' из ${b.entitledDays}',
                    style: TextStyle(
                      fontSize: 15,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            meter(),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Stat(color: violet, value: b.usedDays, label: 'использовано'),
                _Stat(
                  color: pending,
                  value: b.pendingDays,
                  label: 'согласуется',
                ),
                _Stat(
                  color: scheme.outline,
                  value: b.entitledDays,
                  label: 'положено',
                ),
              ],
            ),
            if (!b.continuousSatisfied) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: vacationSoft(context, violet),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppIcon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: context.readableInk(violet),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Одна из частей отпуска — не менее '
                        '${b.minContinuousDays} дней подряд. Дробно можно взять '
                        'ещё ${b.flexibleDaysRemaining} из ${b.flexibleDaysMax} дн.',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onPlan,
            icon: const AppIcon(Icons.beach_access_rounded),
            label: const Text('Запланировать отпуск'),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.color, required this.value, required this.label});

  final Color color;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                Flexible(
                  child: Text(
                    '$value',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NearestCard extends StatelessWidget {
  const _NearestCard({
    required this.request,
    required this.today,
    required this.kinds,
    required this.onTap,
  });

  final LeaveRequest request;
  final String today;
  final List<LeaveKind> kinds;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final color = leaveColor(r);
    final ink = context.readableInk(color);
    final scheme = Theme.of(context).colorScheme;
    final start = vacationParseYmd(r.dateFrom);
    return VacationCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 56,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: vacationSoft(context, color),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  '${start.day}',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: ink,
                    height: 1.1,
                  ),
                ),
                Text(
                  ruMonthsShort[start.month - 1],
                  style: TextStyle(fontSize: 12, color: ink),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  leaveKindLabel(r.kind, r.kindCode, kinds),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatVacationRange(r.dateFrom, r.dateTo)} · '
                  '${daysWord(r.daysCount)}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      leaveCountdown(r, today),
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                    if (isAwaitingDecision(r)) ...[
                      const SizedBox(width: 8),
                      Flexible(child: LeaveStatusPill(request: r, dense: true)),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamToday extends StatelessWidget {
  const _TeamToday({required this.people, required this.onTap});

  final List<AbsenceDay> people;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = people.length;
    return VacationCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          if (n == 0)
            AppIcon(
              Icons.groups_rounded,
              color: toneColor(LeaveTone.positive),
              size: 28,
            )
          else
            SizedBox(
              width: 34.0 + 20 * (n.clamp(1, 3) - 1),
              height: 34,
              child: Stack(
                children: [
                  for (var i = 0; i < n.clamp(0, 3); i++)
                    Positioned(
                      left: 20.0 * i,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: scheme.surface, width: 2),
                        ),
                        child: VacationAvatar(
                          name: people[i].name,
                          size: 30,
                          color: absenceColor(
                            absenceKeyOf(people[i].kind, people[i].kindCode),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n == 0
                      ? 'Сегодня все на месте'
                      : 'Сегодня нет на месте $n '
                            '${vacationPlural(n, 'коллеги', 'коллег', 'коллег')}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (n > 0)
                  Text(
                    people
                            .map((p) => p.name.split(' ').first)
                            .take(3)
                            .join(', ') +
                        (n > 3 ? ' и ещё ${n - 3}' : ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  ),
              ],
            ),
          ),
          AppIcon(Icons.chevron_right_rounded, color: scheme.outline),
        ],
      ),
    );
  }
}
