import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/files/file_device.dart';
import '../../../core/layout/responsive_layout.dart';
import '../../../core/widgets/adaptive_controls.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_search_sheet.dart';
import '../../../core/widgets/app_sheet.dart';
import '../domain/file_logic.dart';
import '../domain/file_models.dart';
import '../domain/file_repository.dart';
import '../domain/files_admin_repository.dart';
import 'bloc/uploads_cubit.dart';

const filesRed = Color(0xFFDC2626);
const filesAmber = Color(0xFFB45309);
const filesGreen = Color(0xFF15803D);
const filesBlue = Color(0xFF2563EB);
const filesGray = Color(0xFF64748B);
const filesFolder = Color(0xFFD97706);

typedef LinkLauncher = Future<bool> Function(Uri uri);

Future<bool> launchFileLink(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

class FilesEnv {
  const FilesEnv({
    required this.disk,
    required this.matters,
    required this.contents,
    required this.uploads,
    required this.queue,
    required this.access,
    required this.admin,
    this.device = const PlatformFileDevice(),
    this.launch = launchFileLink,
  });

  final DiskRepository disk;
  final MattersRepository matters;
  final FileContents contents;
  final FileUploads uploads;
  final UploadsCubit queue;
  final FilesAccessRepository access;
  final FilesAdminRepository admin;
  final FileDevice device;
  final LinkLauncher launch;
}

Future<void> openFileLink(BuildContext context, FilesEnv env, Uri uri) async {
  final opened = await env.launch(uri);
  if (!opened && context.mounted) {
    context.showAppMessage('Не удалось открыть браузер для скачивания');
  }
}

Future<void> downloadFile(
  BuildContext context,
  FilesEnv env,
  FileRef file,
) async {
  final fetch = file.size <= fileMemoryLimit;
  if (fetch) context.showAppMessage('Скачиваем «${file.name}»…');
  try {
    if (!fetch) {
      final uri = await env.contents.link(file);
      if (context.mounted) await openFileLink(context, env, uri);
      return;
    }
    final content = await env.contents.content(file);
    if (!context.mounted) return;
    await saveFile(context, env.device, content);
  } catch (e) {
    if (context.mounted) context.showAppMessage(userErrorText(e));
  }
}

Future<void> saveFile(
  BuildContext context,
  FileDevice device,
  FileBytes content,
) async {
  try {
    final saved = await device.save(content);
    if (saved && context.mounted) context.showAppMessage('Файл сохранён');
  } catch (_) {
    if (context.mounted) context.showAppMessage('Не удалось сохранить файл');
  }
}

Future<void> uploadFiles(
  BuildContext context,
  FilesEnv env,
  UploadTarget target, {
  required String place,
}) async {
  final picked = await pickLocalFiles(
    context,
    env.device,
    title: 'Загрузить файлы',
    several: true,
    problem: (file) => switch (uploadProblem(file.size)) {
      null => null,
      final problem => '«${file.name}»: $problem',
    },
  );
  if (picked.files.isNotEmpty) {
    env.queue.add(picked.files, target, place: place);
  }
  if (picked.error case final error? when context.mounted) {
    context.showAppMessage(error);
  }
}

Future<bool> filesAct(
  BuildContext context,
  Future<String?> action, [
  String? done,
]) async {
  final error = await action;
  final message = error ?? done;
  if (context.mounted && message != null) context.showAppMessage(message);
  return error == null;
}

Future<String?> askFileName(
  BuildContext context, {
  required String title,
  String confirmLabel = 'Сохранить',
  String? message,
  String initial = '',
  bool path = false,
}) async {
  final text = await showAppTextPromptSheet(
    context: context,
    title: title,
    caption: '',
    message: message,
    confirmLabel: confirmLabel,
    icon: path ? Icons.create_new_folder_outlined : Icons.edit_outlined,
    hint: 'Название',
    initialValue: initial,
    required: true,
    minLines: 1,
    maxLines: 3,
    maxLength: fileNameLimit,
  );
  final name = text?.trim();
  if (name == null || name == initial || !context.mounted) return null;
  final problem = diskNameProblem(name, path: path);
  if (problem == null) return name;
  context.showAppMessage(problem);
  return null;
}

Future<FolderPlace?> pickFolderPlace(
  BuildContext context,
  List<FolderPlace> places, {
  required String title,
}) => showAppSearchSheet<FolderPlace>(
  context: context,
  title: title,
  icon: Icons.folder_outlined,
  searchHint: 'Найти папку',
  emptyText: 'Папки не найдены',
  search: (query) => [
    for (final place in places)
      if (query.trim().isEmpty || fileMatches(place.label, query.trim())) place,
  ],
  itemBuilder: (context, place, onTap) => ListTile(
    key: ValueKey('folder-place-${place.id}'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    leading: AppIcon(
      place.id == null ? Icons.storage_outlined : Icons.folder_outlined,
      color: filesFolder,
    ),
    title: Text(
      place.label,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
    ),
    onTap: onTap,
  ),
);

Future<FileLevel?> pickFileLevel(
  BuildContext context, {
  required String title,
  required List<FileLevel> levels,
  FileLevel? selected,
}) => showAppActionSheet<FileLevel>(
  context: context,
  title: title,
  icon: Icons.lock_person_outlined,
  actions: [
    for (final level in levels)
      AppSheetActionItem(
        value: level,
        icon: switch (level) {
          FileLevel.deny || FileLevel.none => Icons.block_rounded,
          FileLevel.read => Icons.visibility_outlined,
          FileLevel.edit => Icons.edit_outlined,
          FileLevel.manage => Icons.shield_outlined,
        },
        label: level.label,
        selected: level == selected,
        danger: level == FileLevel.deny,
      ),
  ],
);

List<AppSheetActionItem<FileSort>> sortActions(
  FileSort current, {
  required bool descending,
}) => [
  for (final sort in FileSort.values)
    AppSheetActionItem(
      value: sort,
      icon: switch (sort) {
        FileSort.name => Icons.sort_by_alpha_rounded,
        FileSort.date => Icons.schedule_rounded,
        FileSort.type => Icons.category_outlined,
        FileSort.size => Icons.sort_rounded,
      },
      label: sort.label,
      hint: sort != current
          ? null
          : descending
          ? 'Сейчас по убыванию'
          : 'Сейчас по возрастанию',
      selected: sort == current,
    ),
];

String fileDate(DateTime? value) {
  if (value == null) return '';
  final format = value.year == DateTime.now().year
      ? DateFormat('d MMM, HH:mm', 'ru')
      : DateFormat('dd.MM.yyyy', 'ru');
  return format.format(value);
}

String actorLabel(FileActor actor) =>
    joinFacts([fileDate(actor.at), actor.name]);

String joinFacts(Iterable<String> facts) =>
    facts.where((fact) => fact.isNotEmpty).join(' · ');

IconData fileKindIcon(FileKind kind) => switch (kind) {
  FileKind.pdf => Icons.picture_as_pdf_outlined,
  FileKind.doc => Icons.description_outlined,
  FileKind.sheet => Icons.table_chart_outlined,
  FileKind.slides => Icons.slideshow_rounded,
  FileKind.email => Icons.mail_outline_rounded,
  FileKind.image => Icons.image_outlined,
  FileKind.archive => Icons.folder_zip_outlined,
  FileKind.text => Icons.notes_rounded,
  FileKind.file => Icons.insert_drive_file_outlined,
};

Color fileKindColor(FileKind kind) => switch (kind) {
  FileKind.pdf => filesRed,
  FileKind.doc => filesBlue,
  FileKind.sheet => filesGreen,
  FileKind.slides => const Color(0xFFEA580C),
  FileKind.email => const Color(0xFF7C3AED),
  FileKind.image => const Color(0xFF0891B2),
  FileKind.archive => filesAmber,
  FileKind.text || FileKind.file => filesGray,
};

class FileBadge extends StatelessWidget {
  const FileBadge({super.key, this.kind, this.selected, this.size = 40});

  final FileKind? kind;
  final bool? selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final kind = this.kind;
    final color = kind == null ? filesFolder : fileKindColor(kind);
    if (selected case final selected?) {
      return SizedBox.square(
        dimension: size,
        child: Center(
          child: AppIcon(
            selected ? Icons.check_circle_rounded : Icons.circle_outlined,
            color: selected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: AppIcon(
        kind == null ? Icons.folder_rounded : fileKindIcon(kind),
        size: size * 0.55,
        color: color,
      ),
    );
  }
}

class FileRow extends StatelessWidget {
  const FileRow({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle = '',
    this.subtitleLines = 2,
    this.tags = const [],
    this.faded = false,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.trailing,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final int subtitleLines;
  final List<Widget> tags;
  final bool faded;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
          ),
          child: Row(
            children: [
              Opacity(opacity: faded ? 0.5 : 1, child: leading),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface.withValues(
                          alpha: faded ? 0.55 : 1,
                        ),
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: subtitleLines,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.3,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Wrap(spacing: 6, runSpacing: 4, children: tags),
                    ],
                  ],
                ),
              ),
              if (trailing case final trailing?) ...[
                const SizedBox(width: 4),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class RowButton extends StatelessWidget {
  const RowButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: AppIcon(
      icon,
      size: 21,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class DocRow extends StatelessWidget {
  const DocRow({
    super.key,
    required this.doc,
    required this.onOpen,
    this.onPreview,
    this.showMatter = false,
  });

  final MatterDoc doc;
  final VoidCallback onOpen;
  final VoidCallback? onPreview;
  final bool showMatter;

  @override
  Widget build(BuildContext context) => FileRow(
    leading: FileBadge(kind: doc.kind),
    title: doc.name,
    subtitle: [
      if (showMatter) joinFacts([doc.clientName, doc.matterName]),
      joinFacts([
        fileSizeLabel(doc.size),
        fileDate(doc.updated.at),
        if (doc.version > 1) 'v${doc.version}',
        if (!showMatter) doc.created.name,
      ]),
    ].where((line) => line.isNotEmpty).join('\n'),
    tags: [
      if (doc.lockedById != null)
        AppTag(
          label: doc.lockedBy.isEmpty
              ? 'На редактировании'
              : 'Взят: ${doc.lockedBy}',
          color: filesAmber,
          icon: Icons.lock_outline_rounded,
        ),
      if (doc.restricted)
        const AppTag(
          label: 'Конфиденциально',
          color: filesRed,
          icon: Icons.shield_outlined,
        ),
    ],
    onTap: onOpen,
    trailing: onPreview == null
        ? null
        : RowButton(
            icon: Icons.visibility_outlined,
            tooltip: 'Просмотр: ${doc.name}',
            onPressed: onPreview!,
          ),
  );
}

class CrumbBar extends StatelessWidget {
  const CrumbBar({
    super.key,
    required this.root,
    required this.path,
    required this.onOpen,
  });

  final String root;
  final List<Crumb> path;
  final ValueChanged<String?> onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final crumbs = [(id: null as String?, name: root), ...path.map(_crumb)];
    return SizedBox(
      height: 36,
      child: Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          padding: PageInsets.horizontal(context),
          child: Row(
            children: [
              for (final (index, crumb) in crumbs.indexed) ...[
                if (index > 0)
                  AppIcon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                InkWell(
                  key: ValueKey('crumb-${crumb.id}'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: index == crumbs.length - 1
                      ? null
                      : () => onOpen(crumb.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    child: Text(
                      crumb.name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: index == crumbs.length - 1
                            ? scheme.onSurface
                            : scheme.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static ({String? id, String name}) _crumb(Crumb crumb) =>
      (id: crumb.id, name: crumb.name);
}

class FilesList extends StatelessWidget {
  const FilesList({
    super.key,
    required this.loading,
    required this.onRefresh,
    required this.count,
    required this.builder,
    required this.empty,
    this.error,
    this.header = const [],
    this.padding,
  });

  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;
  final int count;
  final Widget Function(BuildContext context, int index) builder;
  final Widget empty;
  final List<Widget> header;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final top = [
      if (error case final error?) AppErrorBanner(error, onRetry: onRefresh),
      ...header,
      if (count == 0)
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: AppSpinner()),
          )
        else if (error == null)
          empty,
    ];
    return RefreshIndicator.adaptive(
      onRefresh: onRefresh,
      child: Stack(
        children: [
          ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: padding ?? PageInsets.list(context),
            itemCount: top.length + count,
            itemBuilder: (context, index) => index < top.length
                ? top[index]
                : builder(context, index - top.length),
          ),
          if (loading && count > 0)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 2),
            ),
        ],
      ),
    );
  }
}
