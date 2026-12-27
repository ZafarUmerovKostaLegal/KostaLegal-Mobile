import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../../core/shell/widgets/header_action_button.dart';
import '../bloc/notifications_cubit.dart';
import 'notifications_sheet.dart';

class NotificationsBell extends StatelessWidget {
  const NotificationsBell({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<NotificationsCubit?>();
    if (cubit == null) return _button(context, null, 0);
    return BlocSelector<NotificationsCubit, NotificationsState, int>(
      bloc: cubit,
      selector: (state) => state.unread,
      builder: (context, unread) =>
          _button(context, () => showNotificationsSheet(context), unread),
    );
  }

  Widget _button(BuildContext context, VoidCallback? onPressed, int unread) {
    final scheme = Theme.of(context).colorScheme;
    return Badge(
      isLabelVisible: unread > 0,
      offset: const Offset(-4, 4),
      label: Text(unread > 99 ? '99+' : '$unread'),
      backgroundColor: scheme.error,
      textColor: scheme.onError,
      child: HeaderActionButton(
        icon: Icons.notifications_none_outlined,
        tooltip: AppStrings.of(context).notifications,
        onPressed: onPressed,
      ),
    );
  }
}
