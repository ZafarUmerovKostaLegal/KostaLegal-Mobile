import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/tt_projects_logic.dart';
import '../bloc/tt_catalog_cubit.dart';
import '../tt_projects_ui.dart';
import 'tt_client_form.dart';

class ClientChoice {
  const ClientChoice.open(ProjectInfo this.project);
  const ClientChoice.create() : project = null;

  final ProjectInfo? project;
}

Future<ClientChoice?> showClientSheet(
  BuildContext context,
  String clientId, {
  required bool canManage,
  required DateTime now,
}) => showAppSheet<ClientChoice>(
  context: context,
  expand: true,
  builder: (_) => BlocProvider.value(
    value: context.read<TtCatalogCubit>(),
    child: _ClientSheet(clientId: clientId, canManage: canManage, now: now),
  ),
);

class _ClientSheet extends StatefulWidget {
  const _ClientSheet({
    required this.clientId,
    required this.canManage,
    required this.now,
  });

  final String clientId;
  final bool canManage;
  final DateTime now;

  @override
  State<_ClientSheet> createState() => _ClientSheetState();
}

class _ClientSheetState extends State<_ClientSheet> {
  List<ClientContact>? _contacts;
  String? _contactsError;
  String? _error;
  bool _busy = false;

  TtCatalogCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    try {
      final contacts = await _cubit.contacts(widget.clientId);
      if (!mounted) return;
      setState(() {
        _contacts = contacts;
        _contactsError = null;
      });
    } catch (e) {
      if (mounted) setState(() => _contactsError = userErrorText(e));
    }
  }

  Future<bool> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await action();
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _error = error;
    });
    return error == null;
  }

  Future<void> _editContact([ClientContact? contact]) async {
    final saved = await showContactForm(
      context,
      initial: contact,
      onSave: (value) => _cubit.saveContact(widget.clientId, value),
      onDelete: contact == null
          ? null
          : () => _cubit.deleteContact(widget.clientId, contact.id),
    );
    if (saved && mounted) await _loadContacts();
  }

  Future<void> _archive(ClientInfo client) async {
    final archived = !client.archived;
    final confirmed =
        !archived ||
        await showAppConfirmSheet(
          context: context,
          icon: Icons.archive_outlined,
          title: 'Отправить клиента в архив?',
          message:
              'Пока «${client.name}» в архиве, нельзя менять его контакты '
              'и добавлять проекты. Вернуть можно в любой момент.',
          confirmLabel: 'В архив',
        );
    if (confirmed && mounted) {
      await _run(() => _cubit.setClientArchived(client.id, archived));
    }
  }

  Future<void> _delete(ClientInfo client) async {
    final confirmed = await showAppConfirmSheet(
      context: context,
      icon: Icons.delete_outline_rounded,
      title: 'Удалить клиента?',
      message:
          '«${client.name}» и все его счета будут удалены. Вернуть их '
          'не получится.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    final navigator = Navigator.of(context);
    if (await _run(() => _cubit.deleteClient(client.id))) navigator.pop();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<TtCatalogCubit, TtCatalogState>(
        builder: (context, state) {
          final client = state.client(widget.clientId);
          return client == null
              ? const SizedBox.shrink()
              : _sheet(context, state, client);
        },
      );

  Widget _sheet(BuildContext context, TtCatalogState state, ClientInfo client) {
    final details = client.details;
    final projects = state.projectsOf(client.id)
      ..sort((a, b) {
        final order = projectState(
          a,
          widget.now,
        ).index.compareTo(projectState(b, widget.now).index);
        return order != 0
            ? order
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    final canChange = widget.canManage && !client.archived;
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.business_outlined,
        caption: client.archived ? 'Клиент в архиве' : 'Клиент',
        title: client.name,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProgressSlot(active: _busy),
          if (_error != null) AppErrorBanner(_error!),
          if (details.address.isNotEmpty)
            InfoLine(Icons.place_outlined, details.address),
          if (details.phone.isNotEmpty)
            InfoLine(Icons.phone_outlined, details.phone),
          if (details.email.isNotEmpty)
            InfoLine(
              Icons.mail_outline_rounded,
              details.email,
              onTap: () => writeMail(context, details.email),
            ),
          InfoLine(Icons.receipt_long_outlined, clientTerms(details)),
          if (details.integration != null)
            const InfoLine(Icons.link_rounded, 'Интеграция с MacroView'),
          const SizedBox(height: 10),
          const AppSectionTitle('Контакты'),
          ..._contactRows(details, canChange),
          const SizedBox(height: 10),
          AppSectionTitle('Проекты · ${projects.length}'),
          if (projects.isEmpty) const AppHint('Проектов пока нет'),
          for (final project in projects)
            AppSheetAction(
              icon: Icons.folder_outlined,
              label: project.name,
              hint: [
                if (projectState(project, widget.now) != ProjectState.active)
                  projectState(project, widget.now).label,
                if (project.code.isNotEmpty) project.code,
              ].join(' · '),
              onTap: () => Navigator.pop(context, ClientChoice.open(project)),
            ),
          if (canChange)
            AppSheetAction(
              icon: Icons.create_new_folder_outlined,
              label: 'Новый проект',
              emphasize: true,
              onTap: () => Navigator.pop(context, const ClientChoice.create()),
            ),
          if (widget.canManage) ...[
            const AppSheetDivider(),
            AppSheetAction(
              icon: Icons.edit_outlined,
              label: 'Изменить данные',
              enabled: !_busy,
              onTap: () => showClientForm(
                context,
                initial: details,
                onSave: (draft) => _cubit.saveClient(draft, id: client.id),
              ),
            ),
            AppSheetAction(
              icon: client.archived
                  ? Icons.unarchive_outlined
                  : Icons.archive_outlined,
              label: client.archived ? 'Вернуть из архива' : 'В архив',
              enabled: !_busy,
              onTap: () => _archive(client),
            ),
            AppSheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'Удалить клиента',
              hint: projects.isEmpty
                  ? null
                  : 'Нельзя, пока у клиента есть проекты',
              enabled: !_busy && projects.isEmpty,
              danger: true,
              onTap: () => _delete(client),
            ),
          ],
        ],
      ),
      footer: const AppSheetCancelButton(label: 'Закрыть'),
    );
  }

  List<Widget> _contactRows(ClientDraft client, bool canChange) {
    final contacts = _contacts;
    final primary = ClientContact(
      name: client.contactName,
      phone: client.contactPhone,
      email: client.contactEmail,
    );
    final hasPrimary = primary != const ClientContact(name: '');
    return [
      if (hasPrimary)
        _contactRow(primary, note: 'основной', onTap: () => _write(primary)),
      if (_contactsError case final error?)
        AppErrorBanner(error, onRetry: _loadContacts)
      else if (contacts == null)
        const Padding(
          padding: EdgeInsets.all(12),
          child: Center(child: AppSpinner(strokeWidth: 2)),
        )
      else ...[
        for (final contact in contacts)
          _contactRow(
            contact,
            onTap: () => canChange ? _editContact(contact) : _write(contact),
          ),
        if (contacts.isEmpty && !hasPrimary)
          const AppHint('Контактов пока нет'),
        if (canChange)
          AppSheetAction(
            icon: Icons.person_add_alt_outlined,
            label: 'Добавить контакт',
            emphasize: true,
            onTap: _editContact,
          ),
      ],
    ];
  }

  void _write(ClientContact contact) {
    if (contact.email.isNotEmpty) writeMail(context, contact.email);
  }

  Widget _contactRow(
    ClientContact contact, {
    String? note,
    required VoidCallback onTap,
  }) => AppSheetAction(
    icon: Icons.person_outline_rounded,
    label: contact.name.isEmpty ? 'Без имени' : contact.name,
    hint: [
      ?note,
      if (contact.phone.isNotEmpty) contact.phone,
      if (contact.email.isNotEmpty) contact.email,
    ].join(' · '),
    onTap: onTap,
  );
}
