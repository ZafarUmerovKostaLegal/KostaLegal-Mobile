import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';

typedef _Cubit = FilesLoadCubit<List<DuplicateGroup>>;
typedef _State = FilesLoadState<List<DuplicateGroup>>;

class DuplicatesPage extends StatefulWidget {
  const DuplicatesPage({
    super.key,
    required this.env,
    required this.matterId,
    required this.editable,
    required this.onOpen,
  });

  final FilesEnv env;
  final String matterId;
  final bool editable;
  final Future<void> Function(MatterDoc doc) onOpen;

  @override
  State<DuplicatesPage> createState() => _DuplicatesPageState();
}

class _DuplicatesPageState extends State<DuplicatesPage> {
  late final _cubit = _Cubit(() => widget.env.admin.duplicates(widget.matterId))
    ..load();
  bool _busy = false;

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _remove(List<DuplicateDoc> documents) async {
    if (_busy || documents.isEmpty) return;
    final sure = await showAppConfirmSheet(
      context: context,
      title: 'В корзину?',
      message: documents.length == 1
          ? 'Копию «${documents.single.doc.name}» можно будет восстановить.'
          : 'Копий: ${documents.length}. Оригинал останется, копии можно '
                'будет восстановить.',
      confirmLabel: 'В корзину',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!sure || !mounted) return;
    setState(() => _busy = true);
    var removed = 0;
    final error = await _cubit.run(() async {
      for (final copy in documents) {
        await widget.env.matters.deleteDocument(copy.doc.id);
        removed++;
      }
    });
    if (error != null && removed > 0) await _cubit.load();
    if (!mounted) return;
    setState(() => _busy = false);
    context.showAppMessage(error ?? 'Копии в корзине');
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<_Cubit, _State>(
    bloc: _cubit,
    builder: (context, state) {
      final groups = state.data ?? const <DuplicateGroup>[];
      return FilesScaffold(
        title: 'Дубликаты',
        child: FilesList(
          loading: state.loading,
          error: state.error,
          onRefresh: _cubit.load,
          count: groups.length,
          header: const [
            SizedBox(height: 10),
            AppHint(
              'Одинаковые файлы и одно и то же письмо, сохранённое несколько '
              'раз. Первым идёт оригинал — самый ранний документ. Лишние '
              'копии уходят в корзину, их можно восстановить.',
            ),
          ],
          empty: const AppEmptyState(
            icon: Icons.copy_all_rounded,
            title: 'Дубликатов нет',
            text: 'Каждый файл и каждое письмо хранятся один раз.',
          ),
          builder: (_, index) => _group(groups[index]),
        ),
      );
    },
  );

  Widget _group(DuplicateGroup group) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 16),
      AppSectionTitle(
        group.letter ? 'Одно и то же письмо' : 'Одинаковые файлы',
      ),
      for (final (index, copy) in group.documents.indexed)
        FileRow(
          key: ValueKey('duplicate-${copy.doc.id}'),
          leading: FileBadge(kind: copy.doc.kind),
          title: copy.doc.name,
          subtitleLines: 4,
          subtitle: [
            copy.path.isEmpty ? 'Корень дела' : copy.path,
            joinFacts([
              actorLabel(copy.doc.created),
              fileSizeLabel(copy.doc.size),
              if (copy.doc.version > 1) 'v${copy.doc.version}',
            ]),
          ].join('\n'),
          tags: [
            if (index == 0) const AppTag(label: 'Оригинал', color: filesGreen),
          ],
          onTap: () async {
            await widget.onOpen(copy.doc);
            await _cubit.load();
          },
          trailing: index == 0 || !widget.editable
              ? null
              : RowButton(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'В корзину: ${copy.doc.name}',
                  onPressed: () => _remove([copy]),
                ),
        ),
      if (widget.editable && group.documents.length > 1)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _busy
                ? null
                : () => _remove(group.documents.skip(1).toList()),
            child: const Text('Оставить только оригинал'),
          ),
        ),
    ],
  );
}
