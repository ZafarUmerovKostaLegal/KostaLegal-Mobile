import 'package:flutter/material.dart';

import '../../domain/repositories/tt_admin_repositories.dart';
import '../../time_tracking_composition.dart';

class TtUsersPanel extends StatefulWidget {
  const TtUsersPanel({super.key, this.repository});

  final TtOverviewRepository? repository;

  @override
  State<TtUsersPanel> createState() => _TtUsersPanelState();
}

class _TtUsersPanelState extends State<TtUsersPanel> {
  late final _repository =
      widget.repository ?? TimeTrackingRouteDependencies.of(context).overview;
  late Future<List<TtUser>> _future;
  String _query = '';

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
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Поиск пользователей…',
              prefixIcon: const Icon(Icons.search, size: 18),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _reload,
            child: FutureBuilder<List<TtUser>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Ошибка: ${snap.error}',
                          textAlign: TextAlign.center,
                        ),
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
                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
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
