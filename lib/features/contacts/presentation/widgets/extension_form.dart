import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/contacts_logic.dart';
import '../../domain/contacts_models.dart';
import '../bloc/internal_extensions_cubit.dart';

class ExtensionForm extends StatefulWidget {
  const ExtensionForm({super.key, this.row});

  final InternalExtension? row;

  @override
  State<ExtensionForm> createState() => _ExtensionFormState();
}

class _ExtensionFormState extends State<ExtensionForm> {
  late final _name = TextEditingController(text: widget.row?.fullName);
  late final _extension = TextEditingController(text: widget.row?.extension);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _extension.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final problem = extensionError(
      fullName: _name.text,
      extension: _extension.text,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.read<InternalExtensionsCubit>().save(
      _name.text,
      _extension.text,
      id: widget.row?.id,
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
    header: AppSheetHeader(
      icon: Icons.phone_in_talk_outlined,
      title: widget.row == null ? 'Новый контакт' : 'Изменить контакт',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) AppErrorBanner(_error!),
        AppLabeledField(
          label: 'ФИО сотрудника',
          required: true,
          child: AppTextField(
            key: const ValueKey('extension-name'),
            controller: _name,
            hint: 'Иванов Иван',
            maxLength: 200,
          ),
        ),
        AppLabeledField(
          label: 'Внутренний номер',
          required: true,
          child: AppTextField(
            key: const ValueKey('extension-number'),
            controller: _extension,
            hint: '101',
            keyboard: TextInputType.phone,
            capitalize: false,
            maxLength: 32,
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
