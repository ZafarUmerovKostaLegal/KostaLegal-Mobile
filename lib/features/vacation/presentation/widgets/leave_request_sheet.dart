import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/files/file_preview_page.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/utils/vacation_access.dart';
import '../../domain/utils/vacation_logic.dart';
import '../bloc/vacation_cubit.dart';
import '../pages/request_year_page.dart';
import '../vacation_env.dart';
import '../vacation_ui.dart';

Future<String?> askLeaveComment(
  BuildContext context, {
  required String title,
  required String confirm,
  String? message,
  String hint = 'Комментарий (необязательно)',
  bool destructive = false,
}) {
  return showAppTextPromptSheet(
    context: context,
    icon: destructive
        ? Icons.event_busy_outlined
        : Icons.event_available_outlined,
    caption: 'График отпусков',
    title: title,
    message: message,
    hint: hint,
    confirmLabel: confirm,
    cancelLabel: 'Назад',
    danger: destructive,
  );
}

Future<bool> decideLeave(
  BuildContext context,
  VacationCubit cubit,
  LeaveRequest r, {
  required bool approve,
}) async {
  final final_ =
      r.status == LeaveStatus.pendingFinal || isDirectToManagingPartner(r);
  final comment = await askLeaveComment(
    context,
    title: approve
        ? 'Утвердить заявку #${r.id}?'
        : 'Отклонить заявку #${r.id}?',
    message: approve
        ? (final_
              ? '${r.employeeName}: дни появятся в графике сразу после утверждения.'
              : '${r.employeeName}: заявка уйдёт на финальное утверждение '
                    'управляющему партнёру.')
        : '${r.employeeName} увидит причину отказа. Заявка будет аннулирована.',
    hint: approve ? 'Комментарий (необязательно)' : 'Причина отказа',
    confirm: approve ? 'Утвердить' : 'Отклонить',
    destructive: !approve,
  );
  if (comment == null) return false;
  return approve
      ? cubit.approve(r, reason: comment)
      : cubit.decline(r, reason: comment);
}

Future<void> showLeaveRequestSheet(
  BuildContext context, {
  required int requestId,
}) {
  final cubit = context.read<VacationCubit>();
  final env = context.read<VacationEnv>();
  return showAppSheet<void>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: _LeaveRequestSheet(requestId: requestId, env: env),
    ),
  );
}

class _LeaveRequestSheet extends StatelessWidget {
  const _LeaveRequestSheet({required this.requestId, required this.env});

  final int requestId;
  final VacationEnv env;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VacationCubit, VacationState>(
      builder: (context, state) {
        final r = state.request(requestId);
        if (r == null) {
          return const SizedBox(
            height: 160,
            child: Center(child: Text('Заявка не найдена')),
          );
        }
        return _Body(request: r, state: state, env: env);
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.request, required this.state, required this.env});

  final LeaveRequest request;
  final VacationState state;
  final VacationEnv env;

  Future<void> _delete(BuildContext context, VacationCubit cubit) async {
    final confirmed = await showAppConfirmSheet(
      context: context,
      title: 'Удалить заявку #${request.id}?',
      message:
          'Заявка и её PDF будут удалены безвозвратно. Если отсутствие уже '
          'стоит в графике, эти дни тоже уберутся.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    final navigator = Navigator.of(context);
    if (await cubit.delete(request) && context.mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final r = request;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final cubit = context.read<VacationCubit>();
    final key = absenceKeyOf(r.kind, r.kindCode);
    final busy = state.busyIds.contains(r.id);
    final viewer = state.viewer;
    final canDecide = canDecideLeave(r, viewer);
    final canWithdraw = canWithdrawLeave(r, viewer);
    final canCancel = canCancelApprovedLeave(r, viewer);
    final canDelete = canDeleteLeave(r, viewer);
    final isMine = r.employeeUserId == viewer.id;

    return AppSheetLayout(
      header: AppSheetHeader(
        leading: AbsenceKindBadge(kindKey: key, size: 40),
        caption: 'Заявка #${r.id}',
        title: leaveKindLabel(r.kind, r.kindCode, state.kinds),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      footer: const AppSheetCancelButton(label: 'Закрыть'),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: LeaveStatusPill(request: r),
          ),
          const SizedBox(height: 12),
          VacationCard(
            child: Row(
              children: [
                Expanded(
                  child: _Fact(
                    label: 'Период',
                    value: formatVacationRange(r.dateFrom, r.dateTo),
                  ),
                ),
                Container(
                  width: 1,
                  height: 36,
                  color: scheme.outlineVariant,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                ),
                _Fact(label: 'Дней', value: '${r.daysCount}'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _PersonRow(
            icon: Icons.person_outline_rounded,
            label: isMine ? 'Сотрудник (вы)' : 'Сотрудник',
            value: r.employeeName,
            sub: r.employeePosition,
          ),
          if (r.partnerName != null)
            _PersonRow(
              icon: Icons.verified_user_outlined,
              label: isDirectToManagingPartner(r)
                  ? 'Управляющий партнёр'
                  : 'Курирующий партнёр',
              value: r.partnerName!,
            ),
          if (r.filedByName != null && r.filedByUserId != r.employeeUserId)
            _PersonRow(
              icon: Icons.edit_note_rounded,
              label: 'Подал(а)',
              value: r.filedByName!,
            ),
          if (r.reason != null) ...[
            const SizedBox(height: 8),
            Text(
              'Комментарий',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(r.reason!),
          ],
          const SizedBox(height: 18),
          Text(
            'Ход согласования',
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          ..._timeline(context, r),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => openRequestYear(context, env, r),
            icon: const AppIcon(Icons.calendar_month_outlined),
            label: const Text('Календарь года и коллеги'),
          ),
          const SizedBox(height: 8),
          LoadFileButton(
            label: 'Заявление в PDF',
            icon: Icons.picture_as_pdf_outlined,
            open: () => openVacationFile(
              context,
              env,
              'Заявление #${r.id}.pdf',
              () => cubit.application(r),
            ),
          ),
          if (busy) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
          ],
          if (!busy &&
              (canDecide || canWithdraw || canCancel || canDelete)) ...[
            const SizedBox(height: 10),
            if (canDecide)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.error,
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () =>
                          decideLeave(context, cubit, r, approve: false),
                      icon: const AppIcon(Icons.close_rounded),
                      label: const Text('Отклонить'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () =>
                          decideLeave(context, cubit, r, approve: true),
                      icon: const AppIcon(Icons.check_rounded),
                      label: const Text('Утвердить'),
                    ),
                  ),
                ],
              ),
            if (canWithdraw || canCancel) ...[
              if (canDecide) const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: scheme.error,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  final reason = await askLeaveComment(
                    context,
                    title: canWithdraw
                        ? 'Отозвать заявку?'
                        : 'Отменить утверждённое отсутствие?',
                    message: canWithdraw
                        ? 'Согласование остановится, партнёр получит уведомление.'
                        : 'Дни будут убраны из графика, остаток отпуска '
                              'пересчитается.',
                    confirm: canWithdraw ? 'Отозвать' : 'Отменить',
                    destructive: true,
                  );
                  if (reason == null) return;
                  if (canWithdraw) {
                    await cubit.withdraw(r, reason: reason);
                  } else {
                    await cubit.cancel(r, reason: reason);
                  }
                },
                icon: const AppIcon(Icons.undo_rounded),
                label: Text(
                  canWithdraw ? 'Отозвать заявку' : 'Отменить отпуск',
                ),
              ),
            ],
            if (canDelete) ...[
              if (canDecide || canWithdraw || canCancel)
                const SizedBox(height: 4),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: scheme.error,
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: () => _delete(context, cubit),
                icon: const AppIcon(Icons.delete_outline_rounded),
                label: const Text('Удалить заявку'),
              ),
            ],
          ],
        ],
      ),
    );
  }

  List<Widget> _timeline(BuildContext context, LeaveRequest r) {
    String? at(DateTime? d) => d == null
        ? null
        : '${d.day} ${ruMonthsShort[d.month - 1]} ${d.year}, '
              '${d.hour.toString().padLeft(2, '0')}:'
              '${d.minute.toString().padLeft(2, '0')}';
    final steps = <_Step>[
      _Step(
        title: 'Заявка подана',
        sub: at(r.createdAt),
        state: _StepState.done,
      ),
    ];
    final direct = isDirectToManagingPartner(r);
    switch (r.status) {
      case LeaveStatus.pending:
        steps.add(
          _Step(
            title: direct
                ? 'Решение управляющего партнёра'
                : 'Согласование курирующего партнёра',
            sub: r.partnerName == null
                ? 'Ожидает'
                : 'Ожидает · ${r.partnerName}',
            state: _StepState.current,
          ),
        );
        if (!direct) {
          steps.add(
            const _Step(
              title: 'Утверждение управляющим партнёром',
              state: _StepState.next,
            ),
          );
        }
      case LeaveStatus.pendingFinal:
        steps
          ..add(
            _Step(
              title: 'Согласовано партнёром',
              sub: _join(r.partnerName, at(r.decisionAt)),
              note: r.decisionReason,
              state: _StepState.done,
            ),
          )
          ..add(
            _Step(
              title: 'Утверждение управляющим партнёром',
              sub:
                  'Ожидает · ${r.managingPartnerName ?? 'управляющий партнёр'}',
              state: _StepState.current,
            ),
          );
      case LeaveStatus.approved:
        if (!direct && r.decisionAt != null) {
          steps.add(
            _Step(
              title: 'Согласовано партнёром',
              sub: _join(r.partnerName, at(r.decisionAt)),
              note: r.decisionReason,
              state: _StepState.done,
            ),
          );
        }
        steps.add(
          _Step(
            title: 'Утверждено',
            sub: _join(
              r.managingPartnerName ?? (direct ? r.partnerName : null),
              at(r.finalDecisionAt ?? r.decisionAt),
            ),
            note: r.finalDecisionReason ?? (direct ? r.decisionReason : null),
            state: _StepState.done,
          ),
        );
      case LeaveStatus.declined:
        steps.add(
          _Step(
            title: 'Отклонено',
            sub: at(r.finalDecisionAt ?? r.decisionAt),
            note: r.finalDecisionReason ?? r.decisionReason,
            state: _StepState.failed,
          ),
        );
      case LeaveStatus.cancelled:
        steps.add(
          _Step(
            title: 'Отменено',
            sub: at(r.finalDecisionAt ?? r.decisionAt),
            note: r.finalDecisionReason ?? r.decisionReason,
            state: _StepState.muted,
          ),
        );
    }
    return [
      for (var i = 0; i < steps.length; i++)
        _StepTile(step: steps[i], last: i == steps.length - 1),
    ];
  }

  static String? _join(String? a, String? b) {
    final parts = [a, b].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

Future<void> openVacationFile(
  BuildContext context,
  VacationEnv env,
  String name,
  Future<Uint8List> Function() load,
) async {
  try {
    final bytes = await load();
    if (!context.mounted) return;
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) => FilePreviewPage(
          content: (name: name, bytes: bytes),
          device: env.device,
        ),
      ),
    );
  } catch (error) {
    if (context.mounted) context.showAppMessage(userErrorText(error));
  }
}

class LoadFileButton extends StatefulWidget {
  const LoadFileButton({
    super.key,
    required this.label,
    required this.icon,
    required this.open,
  });

  final String label;
  final IconData icon;
  final Future<void> Function() open;

  @override
  State<LoadFileButton> createState() => _LoadFileButtonState();
}

class _LoadFileButtonState extends State<LoadFileButton> {
  bool _busy = false;

  Future<void> _open() async {
    setState(() => _busy = true);
    await widget.open();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(46),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    onPressed: _busy ? null : _open,
    icon: AppIcon(widget.icon),
    label: Text(_busy ? 'Открываем…' : widget.label),
  );
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.icon,
    required this.label,
    required this.value,
    this.sub,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          VacationAvatar(name: value, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (sub != null)
                  Text(
                    sub!,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          AppIcon(icon, size: 18, color: scheme.outline),
        ],
      ),
    );
  }
}

enum _StepState { done, current, next, failed, muted }

class _Step {
  const _Step({required this.title, required this.state, this.sub, this.note});

  final String title;
  final String? sub;
  final String? note;
  final _StepState state;
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.step, required this.last});

  final _Step step;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (color, icon) = switch (step.state) {
      _StepState.done => (toneColor(LeaveTone.positive), Icons.check_rounded),
      _StepState.current => (
        toneColor(LeaveTone.pending),
        Icons.more_horiz_rounded,
      ),
      _StepState.next => (scheme.outline, Icons.circle_outlined),
      _StepState.failed => (toneColor(LeaveTone.negative), Icons.close_rounded),
      _StepState.muted => (toneColor(LeaveTone.muted), Icons.remove_rounded),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: vacationSoft(context, color),
                    shape: BoxShape.circle,
                  ),
                  child: AppIcon(icon, size: 15, color: color),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: scheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 2, bottom: last ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: step.state == _StepState.next
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface,
                    ),
                  ),
                  if (step.sub != null)
                    Text(
                      step.sub!,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
                  if (step.note != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '«${step.note}»',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
