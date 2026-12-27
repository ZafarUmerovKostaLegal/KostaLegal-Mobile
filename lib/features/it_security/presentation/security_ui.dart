import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/files/file_device.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_icon.dart';
import '../../file_manager/presentation/files_ui.dart';
import '../../file_manager/presentation/pages/file_viewer_page.dart';
import '../domain/security_logic.dart';
import '../domain/security_models.dart';
import '../domain/security_repository.dart';
import 'bloc/security_cubit.dart';

const guardDanger = Color(0xFFDC2626);
const guardSuccess = Color(0xFF16A34A);
const guardInfo = Color(0xFF2563EB);

class SecurityEnv {
  const SecurityEnv({
    required this.repository,
    required this.reports,
    this.device = const PlatformFileDevice(),
    this.now = DateTime.now,
    this.pollEvery = const Duration(seconds: 20),
  });

  final SecurityRepository repository;
  final SecurityReports reports;
  final FileDevice device;
  final DateTime Function() now;
  final Duration pollEvery;
}

extension GuardStatusUi on GuardStatus {
  Color get color => switch (this) {
    GuardStatus.blocked => guardDanger,
    GuardStatus.allowed => guardSuccess,
    GuardStatus.logged => guardInfo,
  };
}

extension GuardKindUi on GuardKind {
  IconData get icon => switch (this) {
    GuardKind.send => Icons.send_outlined,
    GuardKind.clip => Icons.copy_all_outlined,
    GuardKind.copy => Icons.copy_rounded,
    GuardKind.edit => Icons.edit_outlined,
    GuardKind.created => Icons.note_add_outlined,
    GuardKind.open => Icons.login_rounded,
    GuardKind.access => Icons.lock_open_rounded,
  };
}

extension GuardChannelUi on GuardChannel {
  IconData get icon => switch (this) {
    GuardChannel.telegram => Icons.send_rounded,
    GuardChannel.browser => Icons.open_in_new_rounded,
    GuardChannel.clip => Icons.copy_all_outlined,
    GuardChannel.net => Icons.computer_rounded,
    GuardChannel.fs => Icons.folder_outlined,
  };
}

final _time = DateFormat('HH:mm:ss');
final _short = DateFormat('dd.MM.yyyy HH:mm');

String timeLabel(DateTime? at) => at == null ? '—' : _time.format(at);

String shortMoment(DateTime? at) =>
    at == null ? 'Дата неизвестна' : _short.format(at);

String userLine(GuardUser user) => joinFacts([user.login, user.host]);

Future<void> openGuardFile(
  BuildContext context,
  SecurityEnv env, {
  required String id,
  required String name,
  required int size,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute(
    builder: (_) => FileViewerPage(
      device: env.device,
      name: name,
      size: size,
      bytes: () => env.repository.file(id, name),
      onSave: (context, loaded) => loaded == null
          ? saveGuardFile(context, env, id: id, name: name)
          : saveFile(context, env.device, loaded),
    ),
  ),
);

Future<void> saveGuardFile(
  BuildContext context,
  SecurityEnv env, {
  required String id,
  required String name,
}) async {
  context.showAppMessage('Скачиваем «$name»…');
  try {
    final file = await env.repository.file(id, name);
    if (context.mounted) await saveFile(context, env.device, file);
  } catch (e) {
    if (context.mounted) context.showAppMessage(userErrorText(e));
  }
}

Future<void> saveSecurityReport(BuildContext context, SecurityEnv env) async {
  final state = context.read<SecurityCubit>().state;
  context.showAppMessage('Готовим отчёт…');
  try {
    final file = await env.reports.pdf(
      securityReport(state.journal, state.filter, env.now()),
    );
    if (context.mounted) await saveFile(context, env.device, file);
  } catch (_) {
    if (context.mounted) {
      context.showAppMessage('Не удалось подготовить отчёт');
    }
  }
}

class GroupHeader extends StatelessWidget {
  const GroupHeader({
    super.key,
    required this.title,
    required this.summary,
    required this.open,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final String summary;
  final bool open;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            expanded: open,
            button: true,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Row(
                  children: [
                    AnimatedRotation(
                      turns: open ? 0.25 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: AppIcon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          AppHint(summary),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class RankList extends StatelessWidget {
  const RankList({
    super.key,
    required this.title,
    required this.rows,
    required this.color,
  });

  final String title;
  final List<GuardRank> rows;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final top = rows.fold(1, (max, row) => row.count > max ? row.count : max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionTitle(title),
        if (rows.isEmpty) const AppHint('Нет данных'),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          row.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${row.count}',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: ColoredBox(
                      color: scheme.surfaceContainerHighest,
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: row.count / top,
                        child: SizedBox(
                          height: 6,
                          child: ColoredBox(color: color),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
