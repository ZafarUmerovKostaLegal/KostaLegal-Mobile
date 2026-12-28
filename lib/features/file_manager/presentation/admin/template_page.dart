import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_admin_logic.dart';
import '../../domain/file_admin_models.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';

typedef _Cubit = FilesLoadCubit<FolderTemplate>;
typedef _State = FilesLoadState<FolderTemplate>;

class TemplatePage extends StatefulWidget {
  const TemplatePage({super.key, required this.env});

  final FilesEnv env;

  @override
  State<TemplatePage> createState() => _TemplatePageState();
}

class _TemplatePageState extends State<TemplatePage> {
  late final _cubit = _Cubit(widget.env.admin.template)..load();
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _cubit.close();
    _text.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    await filesAct(context, _cubit.run(action), 'Шаблон сохранён');
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _reset() async {
    final sure = await showAppConfirmSheet(
      context: context,
      title: 'Вернуть стандартный шаблон?',
      message:
          'Ваш список папок будет заменён. Уже созданные дела не '
          'изменятся.',
      confirmLabel: 'Вернуть',
    );
    if (sure && mounted) await _run(widget.env.admin.resetTemplate);
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<_Cubit, _State>(
    bloc: _cubit,
    listenWhen: (before, now) => before.data != now.data && now.data != null,
    listener: (_, state) => _text.text = state.data!.folders.join('\n'),
    builder: (context, state) {
      final template = state.data;
      final edit = template?.canEdit ?? false;
      return FilesScaffold(
        title: 'Шаблон структуры дела',
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (state.error case final error?)
              AppErrorBanner(error, onRetry: _cubit.load),
            const AppHint(
              'При первом открытии нового дела папки создаются по этому '
              'шаблону. Вложенность задаётся через «/», например '
              '«Correspondence/Emails».',
            ),
            const SizedBox(height: 12),
            if (template == null && state.loading)
              const Center(child: AppSpinner())
            else if (template != null && !edit) ...[
              for (final folder in template.folders)
                FileRow(leading: const FileBadge(size: 32), title: folder),
              const SizedBox(height: 10),
              const AppHint('Изменять шаблон могут администраторы и партнёры'),
            ] else if (template != null) ...[
              AppTextField(
                controller: _text,
                hint: 'Одна папка на строку',
                lines: 8,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () {
                        final folders = templateFolders(_text.text);
                        if (folders.isEmpty) {
                          context.showAppMessage('Добавьте хотя бы одну папку');
                          return;
                        }
                        _run(() => widget.env.admin.saveTemplate(folders));
                      },
                child: Text(_busy ? 'Сохраняем…' : 'Сохранить'),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: _busy ? null : _reset,
                child: const Text('Вернуть стандартный'),
              ),
            ],
          ],
        ),
      );
    },
  );
}
