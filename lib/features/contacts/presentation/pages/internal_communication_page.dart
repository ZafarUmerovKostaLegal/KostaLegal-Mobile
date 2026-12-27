import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/contacts_logic.dart';
import '../../domain/contacts_models.dart';
import '../bloc/internal_extensions_cubit.dart';
import '../widgets/contact_avatar.dart';
import '../widgets/extension_form.dart';

class InternalCommunicationPage extends StatefulWidget {
  const InternalCommunicationPage({super.key});

  @override
  State<InternalCommunicationPage> createState() =>
      _InternalCommunicationPageState();
}

class _InternalCommunicationPageState extends State<InternalCommunicationPage> {
  final _search = TextEditingController();
  String _query = '';

  InternalExtensionsCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _edit([InternalExtension? row]) async {
    final cubit = _cubit;
    final saved = await showAppSheet<bool>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: ExtensionForm(row: row),
      ),
    );
    if (saved == true && mounted) {
      context.showAppMessage(
        row == null ? 'Контакт добавлен' : 'Контакт сохранён',
      );
    }
  }

  Future<void> _delete(InternalExtension row) async {
    final confirmed = await showAppConfirmSheet(
      context: context,
      title: 'Удалить контакт?',
      message: '«${row.fullName}» пропадёт из внутренней связи.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!confirmed || !mounted) return;
    final error = await _cubit.delete(row.id);
    if (mounted) context.showAppMessage(error ?? 'Контакт удалён');
  }

  Future<void> _copy(InternalExtension row) async {
    await Clipboard.setData(ClipboardData(text: row.extension));
    if (mounted) context.showAppMessage('Номер ${row.extension} скопирован');
  }

  Future<void> _menu(InternalExtension row) async {
    final action = await showAppActionSheet<VoidCallback>(
      context: context,
      title: row.fullName,
      caption: 'Внутренний номер ${row.extension}',
      icon: Icons.phone_in_talk_outlined,
      actions: [
        AppSheetActionItem(
          value: () => _copy(row),
          icon: Icons.copy_rounded,
          label: 'Скопировать номер',
        ),
        AppSheetActionItem(
          value: () => _edit(row),
          icon: Icons.edit_outlined,
          label: 'Изменить',
        ),
        AppSheetActionItem(
          value: () => _delete(row),
          icon: Icons.delete_outline_rounded,
          label: 'Удалить',
          danger: true,
          separated: true,
        ),
      ],
    );
    if (mounted) action?.call();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<InternalExtensionsCubit, InternalExtensionsState>(
        builder: (context, state) => Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: ResponsivePageBody(
            edgeToEdge: true,
            child: Builder(
              builder: (context) => Column(
                children: [
                  PageGutter(child: _toolbar(state)),
                  SizedBox(
                    height: 10,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: state.loading && state.rows.isNotEmpty
                          ? const LinearProgressIndicator(minHeight: 2)
                          : null,
                    ),
                  ),
                  Expanded(
                    child: RefreshIndicator.adaptive(
                      onRefresh: _cubit.load,
                      child: _list(context, state),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _toolbar(InternalExtensionsState state) => Row(
    children: [
      Expanded(
        child: AppSearchField(
          controller: _search,
          hint: 'ФИО или номер',
          onChanged: (query) => setState(() => _query = query),
        ),
      ),
      if (state.canManage) ...[
        const SizedBox(width: 8),
        AppToolButton(
          icon: Icons.add_rounded,
          tooltip: 'Добавить контакт',
          filled: true,
          onPressed: _edit,
        ),
      ],
    ],
  );

  Widget _list(BuildContext context, InternalExtensionsState state) {
    final rows = visibleExtensions(state.rows, _query);
    final error = state.error;
    final scheme = Theme.of(context).colorScheme;
    final side = PageInsets.horizontal(context);
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (error != null)
          SliverPadding(
            padding: side.copyWith(top: 2),
            sliver: SliverToBoxAdapter(
              child: AppErrorBanner(error, onRetry: _cubit.load),
            ),
          ),
        if (rows.isEmpty)
          SliverToBoxAdapter(child: _placeholder(state))
        else ...[
          SliverPadding(
            padding: side.copyWith(top: 2, bottom: 8),
            sliver: SliverToBoxAdapter(
              child: AppHint('Сотрудников: ${rows.length}'),
            ),
          ),
          SliverPadding(
            padding: PageInsets.list(context),
            sliver: DecoratedSliver(
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              sliver: SliverList.separated(
                itemCount: rows.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  thickness: 1,
                  indent: 64,
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                ),
                itemBuilder: (_, index) => _ExtensionRow(
                  key: ValueKey(rows[index].id),
                  row: rows[index],
                  first: index == 0,
                  last: index == rows.length - 1,
                  onTap: () => _copy(rows[index]),
                  onMenu: state.canManage ? () => _menu(rows[index]) : null,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _placeholder(InternalExtensionsState state) {
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 72),
        child: Center(child: AppSpinner()),
      );
    }
    if (state.rows.isNotEmpty) {
      return const AppEmptyState(
        icon: Icons.search_off_rounded,
        title: 'Никого не нашли',
        text: 'Попробуйте изменить запрос.',
      );
    }
    if (state.error != null) return const SizedBox.shrink();
    return AppEmptyState(
      icon: Icons.phone_in_talk_outlined,
      title: 'Внутренних номеров пока нет',
      action: state.canManage
          ? FilledButton(
              onPressed: _edit,
              style: appButtonStyle,
              child: const Text('Добавить первый'),
            )
          : null,
    );
  }
}

class _ExtensionRow extends StatelessWidget {
  const _ExtensionRow({
    super.key,
    required this.row,
    required this.first,
    required this.last,
    required this.onTap,
    required this.onMenu,
  });

  final InternalExtension row;
  final bool first;
  final bool last;
  final VoidCallback onTap;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const corner = Radius.circular(14);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.vertical(
        top: first ? corner : Radius.zero,
        bottom: last ? corner : Radius.zero,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 58),
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 8, onMenu == null ? 14 : 2, 8),
            child: Row(
              children: [
                ContactAvatar(name: row.fullName, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    row.fullName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Text(
                    row.extension,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    semanticsLabel: 'Внутренний номер ${row.extension}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (onMenu != null)
                  IconButton(
                    onPressed: onMenu,
                    tooltip: 'Действия с контактом',
                    icon: AppIcon(
                      Icons.more_vert_rounded,
                      size: 21,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
