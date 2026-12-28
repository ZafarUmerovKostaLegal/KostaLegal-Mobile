import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';
import '../admin/admin_parts.dart';
import '../admin/document_access_page.dart';
import '../bloc/doc_cubit.dart';
import '../files_ui.dart';
import 'file_viewer_page.dart';

typedef FilesViewer = ({int userId, bool manager});

FileRef docRef(
  MatterDoc doc, {
  required bool save,
  bool keep = false,
  int? version,
  int? size,
}) => FileRef(
  id: doc.id,
  name: doc.name,
  size: size ?? doc.size,
  matter: true,
  version: version,
  canSave: save,
  keepIn: keep && doc.matterId.isNotEmpty ? doc.matterId : null,
);

Future<bool> openDocument(
  BuildContext context,
  FilesEnv env,
  MatterDoc doc, {
  required FilesViewer viewer,
}) async {
  final cubit = DocCubit(
    repository: env.matters,
    uploads: env.uploads,
    doc: doc,
  )..load();
  await Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      builder: (_) => BlocProvider(
        create: (_) => cubit,
        child: DocPage(env: env, viewer: viewer),
      ),
    ),
  );
  return cubit.changed;
}

class DocPage extends StatefulWidget {
  const DocPage({super.key, required this.env, required this.viewer});

  final FilesEnv env;
  final FilesViewer viewer;

  @override
  State<DocPage> createState() => _DocPageState();
}

class _DocPageState extends State<DocPage> {
  bool _allEvents = false;

  DocCubit get _cubit => context.read();
  FilesEnv get _env => widget.env;

  Future<void> _rename(MatterDoc doc) async {
    final name = await askFileName(
      context,
      title: 'Название документа',
      initial: doc.name,
    );
    if (name == null || !mounted) return;
    await filesAct(
      context,
      _cubit.run('name', () => _env.matters.updateDocument(doc.id, name: name)),
      'Сохранено',
    );
  }

  Future<void> _type(MatterDoc doc) async {
    final type = await showAppActionSheet<String>(
      context: context,
      title: 'Вид документа',
      caption: '',
      icon: Icons.category_outlined,
      actions: [
        for (final MapEntry(:key, :value) in {
          '': 'Не указан',
          ...fileDocTypes,
        }.entries)
          AppSheetActionItem(
            value: key,
            icon: Icons.description_outlined,
            label: value,
            selected: key == doc.docType,
          ),
      ],
    );
    if (type == null || type == doc.docType || !mounted) return;
    await filesAct(
      context,
      _cubit.run(
        'type',
        () => _env.matters.updateDocument(doc.id, docType: type),
      ),
      'Сохранено',
    );
  }

  Future<void> _describe(MatterDoc doc) async {
    final text = await showAppTextPromptSheet(
      context: context,
      title: 'Описание',
      caption: '',
      confirmLabel: 'Сохранить',
      hint: 'О чём документ',
      initialValue: doc.description,
      maxLength: 4000,
    );
    if (text == null || text.trim() == doc.description || !mounted) return;
    await filesAct(
      context,
      _cubit.run(
        'description',
        () => _env.matters.updateDocument(doc.id, description: text.trim()),
      ),
      'Сохранено',
    );
  }

  Future<void> _move(MatterDoc doc) async {
    MatterView? view;
    final loaded = await filesAct(
      context,
      _cubit.run('folder', () async {
        view = await _env.matters.browse(doc.matterId, null);
      }, reload: false),
    );
    if (!loaded || view == null || !mounted) return;
    final place = await pickFolderPlace(
      context,
      folderPlaces(view!.folders, root: 'Корень дела'),
      title: 'Переместить в…',
    );
    if (place == null || place.id == doc.folderId || !mounted) return;
    await filesAct(
      context,
      _cubit.run('folder', () => _env.matters.moveDocument(doc.id, place.id)),
      'Документ перемещён',
    );
  }

  Future<void> _checkin({required bool withFile}) async {
    PickedFile? file;
    var comment = '';
    if (withFile) {
      final picked = await pickLocalFiles(
        context,
        _env.device,
        title: 'Новая версия',
        problem: (file) => uploadProblem(file.size),
      );
      if (!mounted) return;
      if (picked.error case final error?) context.showAppMessage(error);
      file = picked.files.firstOrNull;
      if (file == null) return;
      final text = await showAppTextPromptSheet(
        context: context,
        title: 'Новая версия',
        caption: '',
        message: 'Файл «${file.name}», ${fileSizeLabel(file.size)}',
        confirmLabel: 'Вернуть',
        hint: 'Комментарий к версии',
        maxLength: 500,
      );
      if (text == null || !mounted) return;
      comment = text.trim();
    }
    await filesAct(
      context,
      _cubit.checkin(file: file, comment: comment),
      file == null
          ? 'Документ возвращён'
          : 'Документ возвращён, версия сохранена',
    );
  }

  Future<void> _discard(MatterDoc doc, {required bool other}) async {
    final sure = await showAppConfirmSheet(
      context: context,
      title: 'Отменить взятие?',
      message: other
          ? 'Документ взял ${doc.lockedBy}. Другие снова смогут его менять.'
          : 'Новая версия не сохранится, документ снова смогут менять другие.',
      confirmLabel: 'Отменить взятие',
    );
    if (!sure || !mounted) return;
    await filesAct(
      context,
      _cubit.run('checkin', () => _env.matters.discardCheckout(doc.id)),
      'Взятие отменено',
    );
  }

  Future<void> _restore(MatterDoc doc, int version) async {
    final sure = await showAppConfirmSheet(
      context: context,
      title: 'Восстановить версию $version?',
      message: 'Она станет текущей: будет создана новая версия.',
      confirmLabel: 'Восстановить',
      icon: Icons.restore_rounded,
    );
    if (!sure || !mounted) return;
    await filesAct(
      context,
      _cubit.run(
        'version-$version',
        () => _env.matters.restoreVersion(doc.id, version),
      ),
      'Версия восстановлена',
    );
  }

  Future<void> _remove(MatterDoc doc) async {
    final sure = await showAppConfirmSheet(
      context: context,
      title: 'В корзину?',
      message: 'Документ «${doc.name}» можно будет восстановить из корзины.',
      confirmLabel: 'В корзину',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!sure || !mounted) return;
    final removed = await filesAct(
      context,
      _cubit.run(
        'delete',
        () => _env.matters.deleteDocument(doc.id),
        reload: false,
      ),
      'Документ в корзине',
    );
    if (removed && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<DocCubit, DocState>(
    builder: (context, state) => Scaffold(
      appBar: AppBar(
        title: const Text('Документ'),
        actions: [
          IconButton(
            tooltip: state.favorite ? 'Убрать из избранного' : 'В избранное',
            onPressed: () => filesAct(context, _cubit.favorite()),
            icon: AppIcon(
              state.favorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: state.favorite ? filesFolder : null,
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ResponsivePageBody(
          edgeToEdge: true,
          child: Builder(
            builder: (context) => RefreshIndicator.adaptive(
              onRefresh: _cubit.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: PageInsets.list(
                  context,
                ).add(const EdgeInsets.only(top: 12)),
                children: _content(context, state),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(BuildContext context, DocState state) {
    final detail = state.detail;
    final doc = detail?.doc ?? _cubit.doc;
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FileBadge(kind: doc.kind, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.name,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                AppHint(
                  joinFacts([
                    doc.number,
                    doc.kind.label,
                    fileSizeLabel(doc.size),
                    'версия ${doc.version}',
                  ]),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      if (state.error case final error?)
        AppErrorBanner(error, onRetry: _cubit.load),
      if (detail == null)
        if (state.loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: AppSpinner()),
          )
        else
          const SizedBox.shrink()
      else
        ..._loaded(context, state, detail),
    ];
  }

  List<Widget> _loaded(BuildContext context, DocState state, DocDetail detail) {
    final doc = detail.doc;
    final rights = docRights(
      detail,
      userId: widget.viewer.userId,
      manager: widget.viewer.manager,
    );
    final busy = state.busy;
    void Function()? when(void Function() action) =>
        busy == null ? action : null;
    final events = _allEvents
        ? detail.activity
        : detail.activity.take(8).toList();
    return [
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => openFile(
                context,
                _env,
                docRef(doc, save: rights.save, keep: detail.level.canEdit),
              ),
              icon: const AppIcon(Icons.visibility_outlined, size: 18),
              label: const Text('Просмотр'),
            ),
          ),
          if (rights.save) ...[
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    downloadFile(context, _env, docRef(doc, save: true)),
                icon: const AppIcon(Icons.download_rounded, size: 18),
                label: const Text('Скачать'),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 10),
      if (doc.lockedById != null)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: filesAmber.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            rights.lockedByOther
                ? 'Взят на редактирование: ${doc.lockedBy}. Менять документ '
                      'можно будет после возврата.'
                : 'Документ взят вами'
                      '${doc.lockedAt == null ? '' : ' ${fileDate(doc.lockedAt)}'}. '
                      'Верните его, когда закончите.',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
        ),
      if (rights.checkout)
        AppSheetAction(
          icon: Icons.lock_outline_rounded,
          label: 'Взять на редактирование',
          hint: 'Другие увидят, что документ занят',
          enabled: busy == null,
          onTap: () => filesAct(
            context,
            _cubit.run('checkout', () => _env.matters.checkout(doc.id)),
            'Документ взят на редактирование',
          ),
        ),
      if (rights.release) ...[
        AppSheetAction(
          icon: Icons.upload_file_rounded,
          label: busy == 'checkin' ? 'Сохраняем…' : 'Вернуть с новой версией',
          enabled: busy == null,
          onTap: () => _checkin(withFile: true),
        ),
        AppSheetAction(
          icon: Icons.lock_open_rounded,
          label: 'Вернуть без изменений',
          enabled: busy == null,
          onTap: () => _checkin(withFile: false),
        ),
        AppSheetAction(
          icon: Icons.undo_rounded,
          label: 'Отменить взятие',
          enabled: busy == null,
          onTap: () => _discard(doc, other: rights.lockedByOther),
        ),
      ],
      if (detail.canShare)
        AppSheetAction(
          icon: Icons.lock_person_outlined,
          label: 'Доступ к файлу',
          hint: doc.restricted
              ? 'Файл видят только автор, партнёры и отмеченные люди'
              : 'Кто видит и может изменять файл',
          onTap: () async {
            await openFilesPage(
              context,
              DocumentAccessPage(
                env: _env,
                documentId: doc.id,
                title: doc.name,
              ),
            );
            _cubit.changed = true;
            await _cubit.load();
          },
        ),
      const SizedBox(height: 10),
      const AppSectionTitle('Свойства'),
      for (final (label, value, edit) in [
        ('Название', doc.name, _rename),
        (
          'Вид документа',
          fileDocTypes[doc.docType] ??
              (doc.docType.isEmpty ? 'Не указан' : doc.docType),
          _type,
        ),
        (
          'Описание',
          doc.description.isEmpty ? 'Нет описания' : doc.description,
          _describe,
        ),
        ('Папка', crumbsLabel(detail.path, root: 'Корень дела'), _move),
      ])
        _Property(
          label: label,
          value: value,
          onEdit: rights.edit ? when(() => edit(doc)) : null,
        ),
      _Property(
        label: 'Дело',
        value: joinFacts([doc.clientName, doc.matterName]),
      ),
      _Property(label: 'Создан', value: actorLabel(doc.created)),
      _Property(label: 'Изменён', value: actorLabel(doc.updated)),
      const SizedBox(height: 14),
      const AppSectionTitle('Версии'),
      for (final version in detail.versions)
        FileRow(
          leading: FileBadge(kind: fileKindOf(version.name)),
          title: version.version == doc.version
              ? 'Версия ${version.version} · текущая'
              : 'Версия ${version.version}',
          subtitleLines: 5,
          subtitle: [
            joinFacts([
              fileSizeLabel(version.size),
              actorLabel(version.author),
            ]),
            version.comment,
          ].where((line) => line.isNotEmpty).join('\n'),
          onTap: () => openFile(
            context,
            _env,
            docRef(
              doc,
              save: rights.save,
              version: version.version,
              size: version.size,
            ),
          ),
          trailing: rights.edit && version.version != doc.version
              ? RowButton(
                  icon: Icons.restore_rounded,
                  tooltip: 'Восстановить версию ${version.version}',
                  onPressed: () => _restore(doc, version.version),
                )
              : null,
        ),
      if (events.isNotEmpty) ...[
        const SizedBox(height: 14),
        const AppSectionTitle('История'),
        for (final event in events)
          _Property(
            label: fileEventLabel(event.action),
            value: [
              actorLabel(event.author),
              event.detail,
            ].where((line) => line.isNotEmpty).join('\n'),
          ),
        if (events.length < detail.activity.length)
          TextButton(
            onPressed: () => setState(() => _allEvents = true),
            child: Text('Показать всё (${detail.activity.length})'),
          ),
      ],
      if (rights.edit) ...[
        const SizedBox(height: 14),
        AppSheetAction(
          icon: Icons.delete_outline_rounded,
          label: 'В корзину',
          danger: true,
          enabled: busy == null,
          onTap: () => _remove(doc),
        ),
      ],
    ];
  }
}

class _Property extends StatelessWidget {
  const _Property({required this.label, required this.value, this.onEdit});

  final String label;
  final String value;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppHint(label),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            if (onEdit != null)
              AppIcon(
                Icons.edit_outlined,
                size: 18,
                color: scheme.onSurfaceVariant,
                semanticLabel: 'Изменить: $label',
              ),
          ],
        ),
      ),
    );
  }
}
