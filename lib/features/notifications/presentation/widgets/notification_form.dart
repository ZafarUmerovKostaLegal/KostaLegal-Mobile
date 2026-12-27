import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/notifications_logic.dart';
import '../bloc/notifications_cubit.dart';

class NotificationForm extends StatefulWidget {
  const NotificationForm({super.key});

  @override
  State<NotificationForm> createState() => _NotificationFormState();
}

class _NotificationFormState extends State<NotificationForm> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final problem = notificationProblem(
      title: _title.text,
      description: _text.text,
    );
    setState(() {
      _error = problem;
      _busy = problem == null;
    });
    if (problem != null) return;
    final error = await context.read<NotificationsCubit>().publish(
      _title.text,
      _text.text,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
    header: const AppSheetHeader(
      icon: Icons.campaign_outlined,
      title: 'Новое уведомление',
      subtitle: 'Его увидят все сотрудники',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) AppErrorBanner(_error!),
        AppLabeledField(
          label: 'Заголовок',
          required: true,
          child: AppTextField(
            key: const ValueKey('notification-title'),
            controller: _title,
            hint: 'О чём сообщаете',
            maxLength: notificationTitleLimit,
          ),
        ),
        AppLabeledField(
          label: 'Текст',
          required: true,
          child: AppTextField(
            key: const ValueKey('notification-text'),
            controller: _text,
            hint: 'Подробности',
            lines: 5,
          ),
        ),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Отправить всем',
      onPrimary: _send,
      busy: _busy,
      primaryFlex: 2,
    ),
  );
}
