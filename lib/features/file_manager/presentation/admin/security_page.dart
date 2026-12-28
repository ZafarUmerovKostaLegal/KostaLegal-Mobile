import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/file_access_logic.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_models.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';
import 'matter_security_page.dart';

typedef _Risks = Map<String, MatterRisk>;

class SecurityPage extends StatefulWidget {
  const SecurityPage({
    super.key,
    required this.env,
    required this.directory,
    required this.onMatter,
    required this.onRequests,
  });

  final FilesEnv env;
  final FilesDirectory directory;
  final ValueChanged<String> onMatter;
  final VoidCallback onRequests;

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  late final _cubit = FilesLoadCubit<_Risks>(widget.env.access.overview)
    ..load();
  final _search = TextEditingController();
  RiskFilter _filter = RiskFilter.all;
  bool _closed = false;

  @override
  void dispose() {
    _cubit.close();
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(FilesMatter matter) async {
    await openFilesPage(
      context,
      MatterSecurityPage(
        env: widget.env,
        matterId: matter.id,
        title: matter.name,
        onFiles: () => widget.onMatter(matter.id),
        onRequests: widget.onRequests,
      ),
    );
    await _cubit.load();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<FilesLoadCubit<_Risks>, FilesLoadState<_Risks>>(
        bloc: _cubit,
        builder: (context, state) => FilesScaffold(
          title: 'Безопасность',
          child: Builder(builder: (context) => _body(context, state)),
        ),
      );

  Widget _body(BuildContext context, FilesLoadState<_Risks> state) {
    final risks = state.data ?? const <String, MatterRisk>{};
    final managed = managedMatters(widget.directory);
    int sum(int Function(MatterRisk risk) of) => managed.fold(
      0,
      (total, matter) => total + of(risks[matter.id] ?? const MatterRisk()),
    );
    final hidden = managed.where((matter) => matter.closed).length;
    final pending = sum((risk) => risk.pending);
    final rows = <Object>[
      for (final group in riskMatters(
        widget.directory,
        risks,
        filter: _filter,
        closed: _closed,
        query: _search.text,
      )) ...[group.client, ...group.matters],
    ];
    return Column(
      children: [
        const SizedBox(height: 10),
        PageGutter(
          child: AppSearchField(
            controller: _search,
            hint: 'Клиент, код или название…',
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 8),
        ChoiceStrip(
          gutter: true,
          values: RiskFilter.values,
          selected: _filter,
          label: (filter) => filter.label,
          onSelected: (filter) => setState(() => _filter = filter),
        ),
        Expanded(
          child: FilesList(
            loading: state.loading,
            error: state.error,
            onRefresh: _cubit.load,
            count: rows.length,
            header: [
              if (pending > 0)
                NoticeCard(
                  text: 'Ждут решения: $pending запросов доступа',
                  icon: Icons.lock_open_rounded,
                  color: filesAmber,
                  onTap: widget.onRequests,
                ),
              if (state.data != null)
                CountGrid([
                  CountTile('${managed.length}', 'Дел'),
                  CountTile('${sum((risk) => risk.rules)}', 'Правил доступа'),
                  CountTile(
                    '${sum((risk) => risk.walls)}',
                    'Этические стены',
                    color: filesRed,
                    onTap: () => setState(() => _filter = RiskFilter.walls),
                  ),
                  CountTile(
                    '${sum((risk) => risk.limited)}',
                    'Временные',
                    color: filesAmber,
                    onTap: () => setState(() => _filter = RiskFilter.temporary),
                  ),
                  CountTile(
                    '${sum((risk) => risk.special)}',
                    'Особый доступ',
                    onTap: () => setState(() => _filter = RiskFilter.special),
                  ),
                ]),
              if (hidden > 0)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _closed = !_closed),
                    child: Text(
                      _closed
                          ? 'Скрыть закрытые ($hidden)'
                          : 'Показать закрытые ($hidden)',
                    ),
                  ),
                ),
            ],
            empty: const AppEmptyState(
              icon: Icons.search_off_rounded,
              title: 'Ничего не найдено',
            ),
            builder: (context, index) => switch (rows[index]) {
              final FilesMatter matter => _matter(
                matter,
                risks[matter.id] ?? const MatterRisk(),
              ),
              final name => Padding(
                padding: const EdgeInsets.only(top: 14),
                child: AppHint('$name'),
              ),
            },
          ),
        ),
      ],
    );
  }

  Widget _matter(FilesMatter matter, MatterRisk risk) => FileRow(
    key: ValueKey('security-${matter.id}'),
    leading: const FileBadge(),
    title: matter.name,
    subtitle: joinFacts([
      matter.code,
      if (risk.rules > 0) 'правил: ${risk.rules}',
    ]),
    faded: matter.closed,
    tags: [
      if (matter.closed) const AppTag(label: 'закрыт', color: filesGray),
      if (risk.walls > 0)
        AppTag(
          label: 'Стены: ${risk.walls}',
          color: filesRed,
          icon: Icons.block_rounded,
        ),
      if (risk.limited > 0)
        AppTag(
          label: 'Временные: ${risk.limited}',
          color: filesAmber,
          icon: Icons.schedule_rounded,
        ),
      if (risk.special > 0)
        AppTag(label: 'Особый доступ: ${risk.special}', color: filesBlue),
      if (risk.pending > 0)
        AppTag(label: 'Запросы: ${risk.pending}', color: filesAmber),
    ],
    onTap: () => _open(matter),
  );
}
