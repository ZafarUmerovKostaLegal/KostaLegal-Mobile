import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/tt_access.dart';
import '../../time_tracking_composition.dart';
import '../tt_report_ui.dart';
import '../widgets/tt_edit_unlock_sheet.dart';

class TtUsersPanel extends StatefulWidget {
  const TtUsersPanel({super.key, this.viewer});

  final User? viewer;

  @override
  State<TtUsersPanel> createState() => _TtUsersPanelState();
}

class _TtUsersPanelState extends State<TtUsersPanel> {
  late final _deps = TimeTrackingRouteDependencies.of(context);
  late final _repository = _deps.overview;
  late Future<List<TtUser>> _future;
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _future = _repository.listUsers();
  }

  Future<void> _reload() async {
    final request = _repository.listUsers();
    setState(() => _future = request);
    await request.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: AppSearchField(
            controller: _search,
            hint: 'Имя или почта',
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: RefreshIndicator.adaptive(
            onRefresh: _reload,
            child: FutureBuilder<List<TtUser>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: AppSpinner());
                }
                if (snap.hasError) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      TtReportFailure(
                        text: userErrorText(snap.error!),
                        onRetry: _reload,
                      ),
                    ],
                  );
                }
                var items = snap.data ?? const <TtUser>[];
                if (_query.isNotEmpty) {
                  items = items
                      .where(
                        (u) =>
                            u.label.toLowerCase().contains(_query) ||
                            u.email.toLowerCase().contains(_query),
                      )
                      .toList();
                }
                if (items.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      Center(child: Text('Нет пользователей')),
                    ],
                  );
                }
                return ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    12,
                    0,
                    12,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, i) {
                    final u = items[i];
                    final open =
                        !u.blocked && canGrantEditUnlock(widget.viewer, u.id);
                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        onTap: open
                            ? () => showTtEditUnlock(
                                context,
                                user: u,
                                tracking: _deps.tracking,
                              )
                            : null,
                        trailing: open
                            ? const AppIcon(Icons.lock_open_rounded, size: 20)
                            : null,
                        title: Text(u.label),
                        subtitle: Text(
                          [
                            u.email,
                            if (u.capacity != null)
                              'норма ${u.capacity!.toStringAsFixed(0)} ч/нед',
                            if (u.blocked) 'блок',
                          ].where((e) => e.isNotEmpty).join(' · '),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
