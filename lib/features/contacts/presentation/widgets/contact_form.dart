import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/contacts_logic.dart';
import '../../domain/contacts_models.dart';
import '../bloc/contacts_cubit.dart';
import 'contact_tile.dart';

class ContactForm extends StatefulWidget {
  const ContactForm({super.key});

  @override
  State<ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<ContactForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  ContactClient? _client;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _pickClient() async {
    final companies = context.read<ContactsCubit>().state.companies;
    final client = await showAppSearchSheet<ContactClient>(
      context: context,
      title: 'Клиент',
      icon: Icons.business_outlined,
      searchHint: 'Название клиента',
      emptyText: 'Клиент не найден',
      search: (query) => searchContactClients(companies, query),
      itemBuilder: (context, client, onTap) => ListTile(
        key: ValueKey(client.id),
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        title: Text(
          client.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        trailing: client.id == _client?.id
            ? AppIcon(
                Icons.check_rounded,
                color: Theme.of(context).colorScheme.primary,
              )
            : null,
        onTap: onTap,
      ),
    );
    if (client != null && mounted) setState(() => _client = client);
  }

  Future<void> _save() async {
    final client = _client;
    final problem = clientPersonError(clientId: client?.id, name: _name.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.read<ContactsCubit>().addPerson(
      client!.id,
      ClientPersonDraft(
        name: _name.text,
        phone: _phone.text,
        email: _email.text,
      ),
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

  ContactCard get _preview => ContactCard(
    id: 'preview',
    name: _name.text.trim().isEmpty ? 'Имя контакта' : _name.text.trim(),
    subtitle: _client?.name ?? 'Компания',
    isClient: true,
  );

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
    header: const AppSheetHeader(
      icon: Icons.person_add_alt_1_outlined,
      title: 'Новая визитка',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) AppErrorBanner(_error!),
        ListenableBuilder(
          listenable: _name,
          builder: (_, _) => ContactTile(card: _preview),
        ),
        const SizedBox(height: 14),
        AppLabeledField(
          label: 'Клиент',
          required: true,
          child: AppPickerField(
            value: _client?.name,
            placeholder: 'Выберите клиента',
            onTap: _pickClient,
          ),
        ),
        AppLabeledField(
          label: 'Имя контакта',
          required: true,
          child: AppTextField(
            key: const ValueKey('contact-name'),
            controller: _name,
            hint: 'Иван Иванов',
          ),
        ),
        AppLabeledField(
          label: 'Телефон',
          child: AppTextField(
            key: const ValueKey('contact-phone'),
            controller: _phone,
            hint: '+998 90 123-45-67',
            keyboard: TextInputType.phone,
            capitalize: false,
          ),
        ),
        AppLabeledField(
          label: 'Почта',
          child: AppTextField(
            key: const ValueKey('contact-email'),
            controller: _email,
            hint: 'name@company.com',
            keyboard: TextInputType.emailAddress,
            capitalize: false,
          ),
        ),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Сохранить',
      onPrimary: _save,
      busy: _busy,
    ),
  );
}
