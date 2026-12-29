import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../bloc/erase_cubit.dart';
import '../bloc/monitoring_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';
import 'audit_page.dart';

class MonitoringPage extends StatefulWidget {
  const MonitoringPage({
    super.key,
    required this.env,
    required this.onAudit,
    required this.onRequests,
  });

  final FilesEnv env;
  final VoidCallback onAudit;
  final VoidCallback onRequests;

  @override
  State<MonitoringPage> createState() => _MonitoringPageState();
}

class _MonitoringPageState extends State<MonitoringPage> {
  late final _cubit = MonitoringCubit(repository: widget.env.admin);
  final _password = TextEditingController();
  bool _visible = false;

  @override
  void dispose() {
    _cubit.close();
    _password.dispose();
    super.dispose();
  }

  void _unlock() {
    final password = _password.text;
    _password.clear();
    _cubit.unlock(password);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<MonitoringCubit, MonitoringState>(
        bloc: _cubit,
        builder: (context, state) => FilesScaffold(
          title: 'Мониторинг',
          actions: [
            if (state.unlocked) ...[
              IconButton(
                tooltip: 'Обновить',
                onPressed: state.busy ? null : _cubit.load,
                icon: const AppIcon(Icons.refresh_rounded),
              ),
              IconButton(
                tooltip: 'Закрыть мониторинг',
                onPressed: _cubit.lock,
                icon: const AppIcon(Icons.lock_outline_rounded),
              ),
            ],
          ],
          child: state.unlocked
              ? _stats(context, state)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: _lock(context, state),
                ),
        ),
      );

  List<Widget> _lock(BuildContext context, MonitoringState state) => [
    const SizedBox(height: 24),
    const Center(child: AppIcon(Icons.lock_outline_rounded, size: 40)),
    const SizedBox(height: 14),
    const Text(
      'Мониторинг защищён паролем',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
    ),
    const SizedBox(height: 6),
    const AppHint(
      'Здесь сводка по диску сервера, активности сотрудников и отказам в '
      'доступе. Введите пароль мониторинга, чтобы открыть страницу.',
    ),
    const SizedBox(height: 18),
    if (state.error case final error?) AppErrorBanner(error),
    TextField(
      controller: _password,
      obscureText: !_visible,
      autocorrect: false,
      enableSuggestions: false,
      onSubmitted: (_) => _unlock(),
      decoration: appInputDecoration(
        context,
        'Пароль мониторинга',
        icon: Icons.lock_outline_rounded,
        suffix: IconButton(
          tooltip: _visible ? 'Скрыть пароль' : 'Показать пароль',
          onPressed: () => setState(() => _visible = !_visible),
          icon: AppIcon(
            _visible
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
        ),
      ),
    ),
    const SizedBox(height: 14),
    FilledButton(
      onPressed: state.busy ? null : _unlock,
      child: Text(state.busy ? 'Проверяем…' : 'Открыть'),
    ),
  ];

  Widget _stats(BuildContext context, MonitoringState state) {
    final stats = state.stats;
    return RefreshIndicator.adaptive(
      onRefresh: _cubit.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (state.error case final error?)
            AppErrorBanner(error, onRetry: _cubit.load),
          if (stats == null)
            if (state.busy)
              const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: AppSpinner()),
              )
            else
              const SizedBox.shrink()
          else
            ..._content(stats, state),
        ],
      ),
    );
  }

  List<Widget> _content(FilesStats stats, MonitoringState state) => [
    AppHint(
      joinFacts([
        'Активность файлового менеджера',
        if (state.updatedAt case final at?)
          'обновлено в ${DateFormat('HH:mm').format(at)}',
      ]),
    ),
    const SizedBox(height: 10),
    if (stats.disk case final disk? when disk.health != DiskHealth.ok)
      NoticeCard(
        text:
            'Диск сервера заполнен на ${disk.percent}% — свободно '
            '${fileSizeLabel(disk.free)}',
        icon: Icons.storage_outlined,
        color: disk.health == DiskHealth.critical ? filesRed : filesAmber,
      ),
    if (stats.deniedDay > 0)
      NoticeCard(
        text:
            'Отказов в доступе за сутки: ${stats.deniedDay} — проверьте '
            'журнал аудита',
        icon: Icons.shield_outlined,
        color: filesRed,
        onTap: widget.onAudit,
      ),
    if (stats.pending > 0)
      NoticeCard(
        text: 'Ждут решения запросов доступа: ${stats.pending}',
        icon: Icons.lock_open_rounded,
        color: filesAmber,
        onTap: widget.onRequests,
      ),
    CountGrid([
      CountTile(
        '${stats.documents}',
        'Документов',
        sub: 'версий: ${stats.versions}',
      ),
      CountTile(
        fileSizeLabel(stats.unique > 0 ? stats.unique : stats.stored),
        'Объём хранилища',
      ),
      CountTile('${stats.uploadsWeek}', 'Загрузок за 7 дней'),
      CountTile('${stats.downloadsDay}', 'Скачиваний за 24 ч'),
      CountTile('${stats.checkedOut}', 'На редактировании'),
      CountTile(
        '${stats.inTrash}',
        'В корзине',
        sub: fileSizeLabel(stats.trashBytes),
      ),
    ]),
    if (stats.disk case final disk?) ..._disk(disk),
    if (stats.tree case final tree?) ..._tree(tree, state),
    _BinCard(env: widget.env, onChanged: _cubit.load),
    ..._ranked(
      'Самые активные сотрудники (7 дней)',
      stats.activeUsers,
      'За 7 дней действий не было',
    ),
    ..._ranked(
      'Самые активные дела (7 дней)',
      stats.activeMatters,
      'За 7 дней действий не было',
    ),
    ..._ranked(
      'Больше всего скачиваний (24 ч)',
      stats.topDownloaders,
      'За сутки ничего не скачивали',
    ),
    const SizedBox(height: 18),
    const AppSectionTitle('Последние отказы в доступе'),
    if (stats.denied.isEmpty)
      const AppHint('Отказов в доступе нет — всё спокойно'),
    for (final event in stats.denied) AuditRow(event: event),
  ];

  List<Widget> _disk(DiskSpace disk) {
    final color = switch (disk.health) {
      DiskHealth.ok => filesGreen,
      DiskHealth.warning => filesAmber,
      DiskHealth.critical => filesRed,
    };
    final free = disk.total <= 0 ? 0 : (disk.free * 100 / disk.total).round();
    return [
      const SizedBox(height: 18),
      Row(
        children: [
          const Expanded(child: AppSectionTitle('Диск сервера')),
          AppTag(label: disk.health.label, color: color),
        ],
      ),
      ShareBar(
        label:
            'Свободно ${fileSizeLabel(disk.free)} из '
            '${fileSizeLabel(disk.total)} ($free%)',
        value: disk.used,
        total: disk.total,
        text: '${disk.percent}% занято',
      ),
      AppHint(
        'Резерв ${fileSizeLabel(disk.reserve)}: при меньшем свободном месте '
        'загрузка больших файлов останавливается',
      ),
      if (disk.health != DiskHealth.ok) ...[
        const SizedBox(height: 6),
        AppHint(
          disk.health == DiskHealth.critical
              ? 'Места почти нет: загрузка больших файлов уже может '
                    'отклоняться. Срочно освободите место или расширьте диск.'
              : 'Свободного места мало. Очистите корзину файлового менеджера, '
                    'удалите старые бэкапы или расширьте диск.',
          error: disk.health == DiskHealth.critical,
        ),
      ],
    ];
  }

  List<Widget> _tree(ServerTree tree, MonitoringState state) => [
    const SizedBox(height: 18),
    const AppSectionTitle('Папки на сервере'),
    const AppHint(
      'Файлы разложены по папкам «Клиент / Дело / папки как в портале». Это '
      'ссылки на хранилище: места не занимают, менять их на сервере нельзя.',
    ),
    const SizedBox(height: 8),
    CountGrid([
      CountTile('${tree.matters}', 'Дел'),
      CountTile('${tree.files}', 'Файлов'),
      CountTile('${tree.pending}', 'Ждут обновления'),
      CountTile(
        '${tree.errors}',
        'Ошибок',
        sub: tree.lastError,
        color: tree.errors > 0 ? filesRed : null,
      ),
    ]),
    const SizedBox(height: 6),
    if (tree.syncedAt != null) AppHint('Обновлено: ${fileDate(tree.syncedAt)}'),
    const SizedBox(height: 6),
    OutlinedButton(
      onPressed: state.rebuilding || state.busy
          ? null
          : () async {
              final error = await _cubit.rebuild();
              if (error != null && mounted) context.showAppMessage(error);
            },
      child: Text(state.rebuilding ? 'Пересобираем…' : 'Пересобрать папки'),
    ),
  ];

  List<Widget> _ranked(String title, List<Ranked> rows, String empty) {
    final most = rows.fold(
      0,
      (most, row) => row.count > most ? row.count : most,
    );
    return [
      const SizedBox(height: 18),
      AppSectionTitle(title),
      if (rows.isEmpty) AppHint(empty),
      for (final row in rows)
        ShareBar(label: row.name, value: row.count, total: most),
    ];
  }
}

class _BinCard extends StatefulWidget {
  const _BinCard({required this.env, required this.onChanged});

  final FilesEnv env;
  final VoidCallback onChanged;

  @override
  State<_BinCard> createState() => _BinCardState();
}

class _BinCardState extends State<_BinCard> {
  static const _short = 8;

  late final _cubit = EraseCubit(
    matters: widget.env.matters,
    admin: widget.env.admin,
  )..load();
  bool _all = false;

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _restore(TrashItem item) async {
    final done = await filesAct(context, _cubit.restore(item), 'Восстановлено');
    if (done && mounted) widget.onChanged();
  }

  Future<void> _erase(List<TrashItem> items) async {
    final size = fileSizeLabel(
      items.fold(0, (sum, item) => sum + binSize(item)),
    );
    final sure = await showAppConfirmSheet(
      context: context,
      title: items.length == 1
          ? 'Удалить навсегда?'
          : 'Удалить навсегда ${items.length} элем.?',
      message: items.length == 1
          ? '«${items.single.name}» и все его версии ($size) будут стёрты с '
                'сервера. Это действие нельзя отменить.'
          : 'Все ${items.length} элем. из корзины и архива ($size) будут '
                'стёрты с сервера вместе со всеми версиями. Это действие '
                'нельзя отменить.',
      confirmLabel: 'Удалить навсегда',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!sure || !mounted) return;
    final (:bytes, :failed) = await _cubit.erase(items);
    if (!mounted) return;
    context.showAppMessage(
      failed > 0
          ? 'Не удалось удалить: $failed'
          : 'Удалено навсегда, освобождено ${fileSizeLabel(bytes)}',
    );
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<EraseCubit, EraseState>(
    bloc: _cubit,
    builder: (context, state) {
      final shown = _all ? state.entries : state.entries.take(_short).toList();
      final rest = state.entries.length - _short;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 18),
          const AppSectionTitle('Удалённые файлы'),
          const AppHint(
            'Всё, что лежит в корзине и в архиве удалённого, и сколько места '
            'это занимает. «Удалить навсегда» стирает файл и все его версии с '
            'сервера — вернуть уже нельзя.',
          ),
          const SizedBox(height: 6),
          if (state.error case final error?)
            AppErrorBanner(error, onRetry: _cubit.load),
          if (state.loading && state.entries.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: AppSpinner()),
            )
          else if (state.entries.isEmpty && state.error == null)
            const AppHint('Корзина пуста — удалённых файлов нет'),
          for (final (:item, :archived) in shown)
            FileRow(
              key: ValueKey('bin-${item.id}'),
              leading: FileBadge(kind: item.folder ? null : item.kind),
              title: item.name,
              subtitleLines: 5,
              subtitle: [
                joinFacts([
                  fileSizeLabel(binSize(item)),
                  item.matterName,
                  if (item.folder) 'файлов: ${item.documents}',
                ]),
                'Удалил ${actorLabel(item.deleted)}',
              ].join('\n'),
              tags: [
                if (archived)
                  const AppTag(label: 'Убран из корзины', color: filesGray),
              ],
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RowButton(
                    icon: Icons.restore_rounded,
                    tooltip: 'Восстановить: ${item.name}',
                    onPressed: () => _restore(item),
                  ),
                  if (item.canPurge)
                    RowButton(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'Удалить навсегда: ${item.name}',
                      onPressed: () => _erase([item]),
                    ),
                ],
              ),
            ),
          if (rest > 0)
            TextButton(
              onPressed: () => setState(() => _all = !_all),
              child: Text(_all ? 'Свернуть' : 'Показать ещё $rest'),
            ),
          if (state.erasable.isNotEmpty)
            TextButton(
              onPressed: state.busy ? null : () => _erase(state.erasable),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: Text(
                state.busy
                    ? 'Удаляем…'
                    : 'Удалить всё навсегда · '
                          '${fileSizeLabel(state.erasable.fold(0, (sum, item) => sum + binSize(item)))}',
              ),
            ),
        ],
      );
    },
  );
}
