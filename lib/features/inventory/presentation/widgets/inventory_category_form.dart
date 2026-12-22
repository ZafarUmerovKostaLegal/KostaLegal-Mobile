import 'package:flutter/material.dart';

import '../../../../core/widgets/app_sheet.dart';
import '../../domain/inventory_models.dart';
import '../inventory_ui.dart';

class InventoryCategoryForm extends StatefulWidget {
  const InventoryCategoryForm({super.key, this.category});

  final InventoryCategory? category;

  @override
  State<InventoryCategoryForm> createState() => _InventoryCategoryFormState();
}

class _InventoryCategoryFormState extends State<InventoryCategoryForm> {
  late final _name = TextEditingController(text: widget.category?.name);
  late final _description = TextEditingController(
    text: widget.category?.description,
  );
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Укажите название категории');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.inventory.saveCategory(
      _name.text,
      _description.text,
      id: widget.category?.id,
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
      icon: Icons.category_outlined,
      title: widget.category == null ? 'Новая категория' : 'Изменить категорию',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) AppErrorBanner(_error!),
        AppLabeledField(
          label: 'Название',
          required: true,
          child: AppTextField(
            key: const ValueKey('category-name'),
            controller: _name,
            hint: 'Например, Ноутбуки',
          ),
        ),
        AppLabeledField(
          label: 'Описание',
          child: AppTextField(
            controller: _description,
            hint: 'Что сюда относится',
            lines: 2,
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
