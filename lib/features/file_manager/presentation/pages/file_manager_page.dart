import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../../domain/file_models.dart';
import '../admin/addin_page.dart';
import '../admin/admin_parts.dart';
import '../admin/audit_page.dart';
import '../admin/mail_rules_page.dart';
import '../admin/matrix_page.dart';
import '../admin/monitoring_page.dart';
import '../admin/security_page.dart';
import '../admin/template_page.dart';
import '../bloc/disk_cubit.dart';
import '../files_ui.dart';
import '../widgets/disk_tab.dart';
import '../widgets/library_tabs.dart';
import '../widgets/matters_tab.dart';
import 'doc_page.dart';
import 'file_viewer_page.dart';
import 'matter_page.dart';

class FileManagerPage extends StatefulWidget {
  const FileManagerPage({
    super.key,
    required this.env,
    required this.canSeeDeleted,
    this.userId,
  });

  final FilesEnv env;
  final bool canSeeDeleted;
  final int? userId;

  @override
  State<FileManagerPage> createState() => _FileManagerPageState();
}

class _FileManagerPageState extends State<FileManagerPage> {
  late final _disk = DiskCubit(repository: widget.env.disk)..refresh();
  late final _directory = DirectoryCubit(widget.env.matters.directory);
  late final _requests = RequestsCubit(
    () => widget.env.matters.requests(all: _all),
  );
  int _tab = 0;
  bool _allRequests = false;

  FilesDirectory? get _rights => _directory.state.data;
  bool get _manager => _rights?.canManage ?? false;
  bool get _all => !_manager || _allRequests;

  FilesViewer get _viewer =>
      (userId: _rights?.userId ?? widget.userId ?? 0, manager: _manager);

  @override
  void initState() {
    super.initState();
    widget.env.queue.attach(widget.userId);
    _directory.load().whenComplete(_requests.load);
  }

  @override
  void dispose() {
    _disk.close();
    _directory.close();
    _requests.close();
    super.dispose();
  }

  Future<void> _matter(String id, [String? folderId]) async {
    await openMatter(
      context,
      widget.env,
      matterId: id,
      viewer: _viewer,
      folderId: folderId,
    );
    await _directory.load();
  }

  void _showRequests() {
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.settings.name != filesAdminRoute);
    setState(() => _tab = 4);
    _requests.load();
  }

  Future<void> _more() async {
    final directory = _rights ?? const FilesDirectory();
    final env = widget.env;
    final picked = await showAppActionSheet<Widget Function()>(
      context: context,
      title: 'Ещё',
      caption: 'Файловый менеджер',
      icon: Icons.more_horiz_rounded,
      actions: [
        AppSheetActionItem(
          value: () => MailRulesPage(env: env, directory: directory),
          icon: Icons.mail_outline_rounded,
          label: 'Правила почты',
          hint: 'Письма сохраняются в дела сами',
        ),
        if (_manager) ...[
          AppSheetActionItem(
            value: () => SecurityPage(
              env: env,
              directory: directory,
              onMatter: _matter,
              onRequests: _showRequests,
            ),
            icon: Icons.shield_outlined,
            label: 'Безопасность',
            hint: 'Кто видит документы дел',
          ),
          AppSheetActionItem(
            value: () => MatrixPage(env: env, directory: directory),
            icon: Icons.apps_rounded,
            label: 'Матрица доступа',
          ),
          AppSheetActionItem(
            value: () => AuditLogPage(env: env, directory: directory),
            icon: Icons.history_rounded,
            label: 'Журнал аудита',
          ),
          AppSheetActionItem(
            value: () => MonitoringPage(
              env: env,
              onRequests: _showRequests,
              onAudit: () => openFilesPage(
                context,
                AuditLogPage(env: env, directory: directory),
              ),
            ),
            icon: Icons.insights_outlined,
            label: 'Мониторинг',
            hint: 'Нужен пароль',
          ),
          AppSheetActionItem(
            value: () => AddinPage(env: env),
            icon: Icons.badge_outlined,
            label: 'Kosta File',
            hint: 'Надстройка Outlook, Word, Excel и PowerPoint',
          ),
          AppSheetActionItem(
            value: () => TemplatePage(env: env),
            icon: Icons.folder_copy_outlined,
            label: 'Шаблоны',
            hint: 'Папки нового дела',
          ),
        ],
      ],
    );
    if (picked == null || !mounted) return;
    await openFilesPage(context, picked());
    await _directory.load();
  }

  Future<void> _document(MatterDoc doc) async {
    await openDocument(context, widget.env, doc, viewer: _viewer);
  }

  FileLevel _level(String matterId) {
    for (final client in _rights?.clients ?? const <FilesClient>[]) {
      for (final matter in client.matters) {
        if (matter.id == matterId) return matter.level;
      }
    }
    return FileLevel.read;
  }

  void _preview(MatterDoc doc) => openFile(
    context,
    widget.env,
    docRef(doc, save: _level(doc.matterId).canManage),
  );

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider.value(value: _disk),
      BlocProvider.value(value: _directory),
    ],
    child: BlocBuilder<RequestsCubit, RequestsState>(
      bloc: _requests,
      builder: (context, requests) => AppTabScaffold(
        items: [
          const FloatingNavItem(
            label: 'Диск',
            icon: Icons.storage_outlined,
            selectedIcon: Icons.storage_rounded,
          ),
          const FloatingNavItem(
            label: 'Дела',
            icon: Icons.business_center_outlined,
            selectedIcon: Icons.business_center_rounded,
          ),
          const FloatingNavItem(
            label: 'Избранное',
            icon: Icons.star_border_rounded,
            selectedIcon: Icons.star_rounded,
          ),
          const FloatingNavItem(
            label: 'Корзина',
            icon: Icons.delete_outline_rounded,
            selectedIcon: Icons.delete_rounded,
          ),
          FloatingNavItem(
            label: 'Запросы',
            icon: Icons.lock_person_outlined,
            selectedIcon: Icons.lock_person_rounded,
            badgeCount: !_manager
                ? 0
                : requests.data
                          ?.where((row) => row.status == RequestStatus.pending)
                          .length ??
                      0,
          ),
        ],
        selectedIndex: _tab,
        onSelected: (index) => setState(() => _tab = index),
        body: ResponsivePageBody(
          edgeToEdge: true,
          child: Builder(
            builder: (context) => switch (_tab) {
              0 => DiskTab(
                env: widget.env,
                canSeeDeleted: widget.canSeeDeleted,
              ),
              1 => MattersTab(
                env: widget.env,
                onMatter: _matter,
                onDocument: _document,
                onPreview: _preview,
                onRequested: _requests.load,
                onMore: _more,
              ),
              2 => FavoritesTab(
                env: widget.env,
                onMatter: _matter,
                onDocument: _document,
                onPreview: _preview,
              ),
              3 => TrashTab(
                env: widget.env,
                superAdmin: _rights?.superAdmin ?? false,
              ),
              _ => RequestsTab(
                env: widget.env,
                cubit: _requests,
                manager: _manager,
                all: _allRequests,
                onAll: (all) {
                  setState(() => _allRequests = all);
                  _requests.load();
                },
              ),
            },
          ),
        ),
      ),
    ),
  );
}
