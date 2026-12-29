import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_toolbar_scaffold.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';

class DeletedFilesPage extends StatefulWidget {
  const DeletedFilesPage({super.key, required this.env});

  final FilesEnv env;

  @override
  State<DeletedFilesPage> createState() => _DeletedFilesPageState();
}

class _DeletedFilesPageState extends State<DeletedFilesPage> {
  late final _cubit = FilesLoadCubit<List<DeletedFile>>(widget.env.disk.deleted)
    ..load();
  final _search = TextEditingController();
  String? _busy;

  @override
  void dispose() {
    _cubit.close();
    _search.dispose();
    super.dispose();
  }

  Future<void> _restore(DeletedFile file) async {
    if (_busy != null) return;
    setState(() => _busy = file.id);
    await filesAct(
      context,
      _cubit.run(() => widget.env.disk.restore(file.id)),
      'Файл восстановлен',
    );
    if (mounted) setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) => AppToolbarScaffold(
    toolbar: AppToolbarRow(
      search: AppSearchField(
        controller: _search,
        hint: 'Имя, папка или кто удалил',
        onChanged: (_) => setState(() {}),
      ),
    ),
    appBar: AppBar(title: const Text('Удалённые файлы')),
    body: SafeArea(
      top: false,
      bottom: false,
      child: ResponsivePageBody(
        edgeToEdge: true,
        child:
            BlocBuilder<
              FilesLoadCubit<List<DeletedFile>>,
              FilesLoadState<List<DeletedFile>>
            >(
              bloc: _cubit,
              builder: (context, state) {
                final query = _search.text.trim();
                final files = [
                  for (final file in state.data ?? const <DeletedFile>[])
                    if (query.isEmpty ||
                        fileMatches(
                          '${file.name} ${file.path} ${file.deleted.name}',
                          query,
                        ))
                      file,
                ];
                return FilesList(
                  loading: state.loading,
                  error: state.error,
                  onRefresh: _cubit.load,
                  count: files.length,
                  header: [
                    const AppHint(
                      'Всё, что удалили с Диска и из задач Legal Hub. Файл '
                      'Диска можно вернуть в его папку.',
                    ),
                    const SizedBox(height: 4),
                  ],
                  empty: const AppEmptyState(
                    icon: Icons.delete_outline_rounded,
                    title: 'Удалённых файлов нет',
                  ),
                  builder: (context, index) {
                    final file = files[index];
                    return FileRow(
                      key: ValueKey('deleted-${file.id}'),
                      leading: FileBadge(kind: fileKindOf(file.name)),
                      title: file.name,
                      subtitleLines: 4,
                      subtitle: [
                        joinFacts([
                          fileSizeLabel(file.size),
                          file.fromTask
                              ? 'Вложение задачи'
                              : file.path.isEmpty
                              ? 'Диск'
                              : file.path,
                        ]),
                        'Удалено: ${actorLabel(file.deleted)}',
                      ].join('\n'),
                      trailing: file.fromTask
                          ? null
                          : TextButton(
                              onPressed: _busy == null
                                  ? () => _restore(file)
                                  : null,
                              child: Text(
                                _busy == file.id ? 'Возвращаем…' : 'Вернуть',
                              ),
                            ),
                    );
                  },
                );
              },
            ),
      ),
    ),
  );
}
