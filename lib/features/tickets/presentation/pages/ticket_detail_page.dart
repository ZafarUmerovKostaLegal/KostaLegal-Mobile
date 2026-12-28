import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../bloc/ticket_detail_bloc.dart';
import '../ticket_attachment_picker.dart';
import '../widgets/ticket_detail_content.dart';

class TicketDetailPage extends StatefulWidget {
  const TicketDetailPage({
    super.key,
    required this.uuid,
    this.pickAttachment = pickTicketAttachment,
    this.device = const PlatformFileDevice(),
  });

  final String uuid;
  final TicketAttachmentPicker pickAttachment;
  final FileDevice device;

  @override
  State<TicketDetailPage> createState() => _TicketDetailPageState();
}

class _TicketDetailPageState extends State<TicketDetailPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  void _load() {
    final auth = context.read<AuthBloc>().state;
    if (auth is AuthAuthenticated) {
      context.read<TicketDetailBloc>().add(
        TicketDetailStarted(
          uuid: widget.uuid,
          meId: auth.user.id,
          role: auth.user.role,
          position: auth.user.position,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<TicketDetailBloc>();
    return BlocConsumer<TicketDetailBloc, TicketDetailState>(
      listenWhen: (previous, current) =>
          current is TicketDetailReady &&
          current.errorMessage != null &&
          (previous is! TicketDetailReady ||
              previous.errorMessage != current.errorMessage),
      listener: (context, state) {
        final ready = state as TicketDetailReady;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ready.errorMessage!)));
      },
      builder: (context, state) => switch (state) {
        TicketDetailFailure(:final message) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: _load, child: const Text('Повторить')),
              ],
            ),
          ),
        ),
        TicketDetailReady() => TicketDetailContent(
          key: ValueKey(state.uuid),
          ready: state,
          pickAttachment: widget.pickAttachment,
          device: widget.device,
          actions: TicketDetailActions(
            partners: bloc.partners,
            submit: bloc.submitForApproval,
            approve: bloc.approve,
            reject: bloc.reject,
            attachment: bloc.attachment,
          ),
          onSave: bloc.edit,
          onStatusChanged: (value) =>
              bloc.add(TicketDetailStatusChanged(value)),
          onComment: (value) => bloc.add(TicketDetailCommentSubmitted(value)),
          onRefresh: () async {
            bloc.add(const TicketDetailRefreshed());
            await Future<void>.delayed(const Duration(milliseconds: 350));
          },
        ),
        _ => const Center(child: AppSpinner()),
      },
    );
  }
}
