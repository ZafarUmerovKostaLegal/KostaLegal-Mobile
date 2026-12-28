import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/route_access.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/app_notification.dart';
import '../../domain/notifications_logic.dart';
import '../bloc/notifications_cubit.dart';
import '../notification_target.dart';
import 'notification_form.dart';
import 'notification_photo.dart';

Future<void> showNotificationsSheet(BuildContext context) async {
  final cubit = context.read<NotificationsCubit>();
  final router = GoRouter.of(context);
  cubit.load();
  final target = await showAppSheet<String>(
    context: context,
    expand: true,
    builder: (_) =>
        BlocProvider.value(value: cubit, child: const NotificationsSheet()),
  );
  if (target != null) router.push(target);
}

class NotificationsSheet extends StatefulWidget {
  const NotificationsSheet({super.key});

  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<NotificationsSheet> {
  final _search = TextEditingController();
  String _query = '';
  AppNotification? _opened;

  NotificationsCubit get _cubit => context.read();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(AppNotification item) {
    _cubit.open(item);
    setState(() => _opened = item);
  }

  Future<void> _publish() async {
    final cubit = _cubit;
    final sent = await showAppSheet<bool>(
      context: context,
      builder: (_) =>
          BlocProvider.value(value: cubit, child: const NotificationForm()),
    );
    if (sent == true && mounted) {
      context.showAppMessage('Уведомление отправлено');
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<NotificationsCubit, NotificationsState>(
        builder: (context, state) {
          final opened = _opened;
          return opened == null ? _list(state) : _detail(state, opened);
        },
      );

  Widget _detail(NotificationsState state, AppNotification item) {
    final scheme = Theme.of(context).colorScheme;
    final text = notificationText(item);
    final user = state.user;
    final target = notificationTarget(item);
    final reachable =
        target != null &&
        user != null &&
        routeAccessRedirect(user, Uri.parse(target).path) == null;
    void back() => setState(() => _opened = null);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: AppSheetLayout(
        bodyPadding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        header: AppSheetHeader(
          icon: Icons.notifications_none_outlined,
          title: item.title,
          subtitle: notificationDate(item.createdAt),
        ),
        body: Align(
          alignment: Alignment.topLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(
                text.isEmpty ? 'Без описания' : text,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: text.isEmpty
                      ? scheme.onSurfaceVariant
                      : scheme.onSurface,
                ),
              ),
              if (item.photoPath case final path?) ...[
                const SizedBox(height: 14),
                NotificationPhoto(path: path, load: _cubit.photo),
              ],
            ],
          ),
        ),
        footer: reachable
            ? AppSheetFooterButtons(
                primaryLabel: 'Перейти',
                secondaryLabel: 'К списку',
                onSecondary: back,
                onPrimary: () => Navigator.of(context).pop(target),
              )
            : AppSheetCancelButton(label: 'К списку', onPressed: back),
      ),
    );
  }

  Widget _list(NotificationsState state) {
    final items = matchingNotifications(state.items, _query);
    final error = state.error;
    return AppSheetLayout(
      scrollable: false,
      bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      header: AppSheetHeader(
        icon: Icons.notifications_none_outlined,
        title: 'Уведомления',
        subtitle: state.unread > 0 ? 'Непрочитанных: ${state.unread}' : null,
      ),
      body: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: _search,
                  hint: 'Поиск по уведомлениям',
                  onChanged: (query) => setState(() => _query = query),
                ),
              ),
              if (state.unread > 0) ...[
                const SizedBox(width: 8),
                AppToolButton(
                  icon: Icons.done_all_rounded,
                  tooltip: 'Прочитать все',
                  onPressed: _cubit.readAll,
                ),
              ],
              if (state.canPublish) ...[
                const SizedBox(width: 8),
                AppToolButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Новое уведомление',
                  filled: true,
                  onPressed: _publish,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: RefreshIndicator.adaptive(
              onRefresh: _cubit.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  if (error != null)
                    AppErrorBanner(error, onRetry: _cubit.load),
                  if (items.isEmpty) _placeholder(state),
                  for (final item in items)
                    _NotificationTile(
                      key: ValueKey(item.uuid),
                      item: item,
                      read: state.isRead(item),
                      onTap: () => _open(item),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      footer: const AppSheetCancelButton(label: 'Закрыть'),
    );
  }

  Widget _placeholder(NotificationsState state) {
    if (state.items.isNotEmpty) {
      return const AppEmptyState(
        icon: Icons.search_off_rounded,
        title: 'Ничего не нашли',
        text: 'Попробуйте изменить запрос.',
      );
    }
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 72),
        child: Center(child: AppSpinner()),
      );
    }
    if (state.error != null) return const SizedBox.shrink();
    return const AppEmptyState(
      icon: Icons.notifications_none_outlined,
      title: 'Уведомлений нет',
      text: 'Здесь появятся объявления и личные уведомления.',
    );
  }
}

String notificationDate(DateTime? date) =>
    date == null ? '' : DateFormat('d MMMM, HH:mm', 'ru').format(date);

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    super.key,
    required this.item,
    required this.read,
    required this.onTap,
  });

  final AppNotification item;
  final bool read;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = notificationText(item);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: read
            ? scheme.surface.withValues(alpha: 0.5)
            : scheme.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 10),
                  child: Semantics(
                    label: read ? null : 'Не прочитано',
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: read ? scheme.outlineVariant : scheme.primary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.3,
                          fontWeight: read ? FontWeight.w500 : FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (text.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Text(
                        notificationDate(item.createdAt),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                AppIcon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
