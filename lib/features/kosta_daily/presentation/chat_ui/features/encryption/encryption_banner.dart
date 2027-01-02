import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/widgets/app_icon.dart';
import '../../../../domain/entities/chat_encryption.dart';
import '../../../encryption/encryption_cubit.dart';
import '../../models/models.dart';
import 'encryption_panel.dart';

bool canShowEncryption(BuildContext context, Chat chat) {
  final phase = context.read<EncryptionCubit>().state?.phase;
  return (chat.room?.canBeEncrypted ?? false) &&
      phase != null &&
      phase != ChatEncryptionPhase.off;
}

class EncryptionBanner extends StatelessWidget {
  const EncryptionBanner({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<EncryptionCubit, ChatEncryptionStatus?>(
        builder: (context, status) {
          final (text, action) = switch (status) {
            ChatEncryptionStatus(
              phase: ChatEncryptionPhase.locked,
              autoKeys: true,
            ) =>
              (
                'Чтобы открыть переписку здесь, один раз зайдите в Kosta Daily '
                    'на прежнем устройстве',
                'Подробнее',
              ),
            ChatEncryptionStatus(phase: ChatEncryptionPhase.locked) => (
              'Подтвердите это устройство, чтобы читать зашифрованные чаты',
              'Подтвердить',
            ),
            ChatEncryptionStatus(
              phase: ChatEncryptionPhase.off,
              canManage: true,
            ) =>
              ('Включите сквозное шифрование личных чатов и групп', 'Включить'),
            _ => (null, null),
          };
          if (text == null) return const SizedBox.shrink();
          final scheme = Theme.of(context).colorScheme;
          return Material(
            color: scheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  AppIcon(
                    Icons.lock_outline_rounded,
                    size: 20,
                    color: scheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => showEncryptionPanel(context),
                    child: Text(action!),
                  ),
                ],
              ),
            ),
          );
        },
      );
}
