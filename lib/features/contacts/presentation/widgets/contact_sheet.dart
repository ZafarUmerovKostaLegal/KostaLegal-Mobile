import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/contacts_logic.dart';
import '../../domain/contacts_models.dart';
import '../contact_actions.dart';
import 'contact_avatar.dart';

class ContactSheet extends StatefulWidget {
  const ContactSheet({super.key, required this.card, required this.actions});

  final ContactCard card;
  final ContactActions actions;

  @override
  State<ContactSheet> createState() => _ContactSheetState();
}

class _ContactSheetState extends State<ContactSheet> {
  String? _notice;
  String? _error;

  void _show({String? notice, String? error}) {
    if (!mounted) return;
    setState(() {
      _notice = notice;
      _error = error;
    });
  }

  Future<void> _open(Uri uri, String problem) async {
    final opened = await widget.actions.open(uri);
    if (!opened) _show(error: problem);
  }

  Future<void> _copy(String value, String notice) async {
    await Clipboard.setData(ClipboardData(text: value));
    _show(notice: notice);
  }

  Future<void> _save() async {
    try {
      await widget.actions.saveToPhone(widget.card);
    } catch (_) {
      _show(error: 'Не удалось открыть контакты телефона');
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final scheme = Theme.of(context).colorScheme;
    final phone = phoneUri(card.phone);
    final mail = mailUri(card.email);
    final reachable = card.phone.isNotEmpty || card.email.isNotEmpty;
    return AppSheetLayout(
      bodyPadding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
      header: null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ContactAvatar(
              name: card.name,
              picture: card.picture,
              size: 76,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            card.name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          if (card.subtitle.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              card.subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (card.isPrimary) ...[
            const SizedBox(height: 8),
            Center(
              child: AppTag(label: 'Основной контакт', color: scheme.primary),
            ),
          ],
          const SizedBox(height: 16),
          if (_error != null) AppErrorBanner(_error!),
          if (card.phone.isNotEmpty)
            _ContactRow(
              icon: Icons.call_outlined,
              value: card.phone,
              label: 'Телефон',
              onTap: phone == null
                  ? null
                  : () => _open(phone, 'Не удалось открыть набор номера'),
              onCopy: () => _copy(card.phone, 'Телефон скопирован'),
            ),
          if (card.email.isNotEmpty)
            _ContactRow(
              icon: Icons.mail_outline_rounded,
              value: card.email,
              label: 'Почта',
              onTap: mail == null
                  ? null
                  : () => _open(mail, 'Не нашли почтовое приложение'),
              onCopy: () => _copy(card.email, 'Почта скопирована'),
            ),
          if (!reachable)
            const Center(child: AppHint('Телефон и почта не указаны')),
          if (_notice != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Center(child: AppHint(_notice!)),
            ),
          if (reachable) ...[
            const SizedBox(height: 4),
            SizedBox(
              height: 44,
              child: FilledButton.icon(
                onPressed: _save,
                style: appButtonStyle,
                icon: const AppIcon(Icons.person_add_alt_1_outlined, size: 20),
                label: const Text('Сохранить в телефон'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
    required this.onCopy,
  });

  final IconData icon;
  final String value;
  final String label;
  final VoidCallback? onTap;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Row(
              children: [
                AppSheetIconTile(icon: icon),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      AppHint(label),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onCopy,
                  tooltip: 'Скопировать',
                  icon: AppIcon(
                    Icons.copy_rounded,
                    size: 19,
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
