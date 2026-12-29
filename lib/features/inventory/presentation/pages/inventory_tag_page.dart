import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/inventory_models.dart';
import '../bloc/inventory_tag_cubit.dart';
import '../inventory_ui.dart';
import '../widgets/inventory_category_picker.dart';

class InventoryTagPage extends StatelessWidget {
  const InventoryTagPage({super.key, required this.onOpenInventory});

  final VoidCallback onOpenInventory;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    body: BlocBuilder<InventoryTagCubit, InventoryTagState>(
      builder: (context, state) => ResponsivePageBody(
        maxWidth: 560,
        top: 0,
        edgeToEdge: true,
        child: Builder(
          builder: (context) => ListView(
            padding: PageInsets.list(context, top: 12),
            children: [
              if (state.loading)
                const Padding(
                  padding: EdgeInsets.only(top: 96),
                  child: Center(child: AppSpinner()),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: context.invScheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.invScheme.outlineVariant),
                  ),
                  child: _content(context, state),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context, InventoryTagState state) {
    final open = OutlinedButton(
      style: appButtonStyle,
      onPressed: onOpenInventory,
      child: const Text('Открыть инвентаризацию'),
    );
    if (state.code == null) {
      return AppEmptyState(
        icon: Icons.qr_code_2_rounded,
        title: 'Код не распознан',
        text: 'Эта наклейка не из набора QR для техники.',
        action: open,
      );
    }
    if (state.error != null) {
      return AppEmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Не удалось открыть код',
        text: state.error,
        action: FilledButton(
          style: appButtonStyle,
          onPressed: context.read<InventoryTagCubit>().load,
          child: const Text('Повторить'),
        ),
      );
    }
    final item = state.item;
    return item == null
        ? _UnknownTag(state: state)
        : _KnownTag(state: state, item: item, action: open);
  }
}

class _KnownTag extends StatelessWidget {
  const _KnownTag({
    required this.state,
    required this.item,
    required this.action,
  });

  final InventoryTagState state;
  final InventoryItem item;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final scheme = context.invScheme;
    final serial = item.serialNumber.trim();
    final description = item.description.trim();
    TextStyle text(double size, FontWeight weight, [Color? color]) => TextStyle(
      fontSize: size,
      height: 1.35,
      fontWeight: weight,
      color: color ?? scheme.onSurface,
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(state.code!, style: text(12.5, FontWeight.w700, scheme.primary)),
          const SizedBox(height: 4),
          Text(item.name, style: text(19, FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              inventoryStatusTag(item.status, state.statusLabel),
              if (item.archived)
                const AppTag(
                  label: 'Карточка в архиве',
                  color: inventoryMutedColor,
                  icon: Icons.archive_outlined,
                ),
            ],
          ),
          const SizedBox(height: 14),
          for (final (label, value) in [
            ('Категория', state.categoryName),
            ('Серийный номер', serial.isEmpty ? '—' : serial),
            ('Инвентарный номер', item.inventoryNumber),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 142, child: AppHint(label)),
                  Expanded(
                    child: Text(value, style: text(13.5, FontWeight.w600)),
                  ),
                ],
              ),
            ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(description, style: text(13.5, FontWeight.w500)),
          ],
          const SizedBox(height: 14),
          action,
        ],
      ),
    );
  }
}

class _UnknownTag extends StatefulWidget {
  const _UnknownTag({required this.state});

  final InventoryTagState state;

  @override
  State<_UnknownTag> createState() => _UnknownTagState();
}

class _UnknownTagState extends State<_UnknownTag> {
  final _name = TextEditingController();
  final _serial = TextEditingController();
  late int? _categoryId = widget.state.categories.firstOrNull?.id;
  String _status = 'in_stock';
  bool _adding = false;

  @override
  void dispose() {
    _name.dispose();
    _serial.dispose();
    super.dispose();
  }

  Future<void> _pickCategory() async {
    final id = await pickInventoryCategory(
      context,
      categories: widget.state.categories,
      selectedId: _categoryId,
    );
    if (id != null && mounted) setState(() => _categoryId = id);
  }

  String get _explanation {
    const intro = 'На этот QR ещё не заведена карточка. ';
    if (!widget.state.canAdd) {
      return '$introДобавить технику могут IT, офис-менеджер, партнёр или '
          'администратор.';
    }
    return widget.state.categories.isEmpty
        ? 'Сначала создайте категорию в инвентаризации, затем вернитесь к '
              'этому коду.'
        : '$introНаклейте код на устройство, затем добавьте данные в '
              'системе.';
  }

  @override
  Widget build(BuildContext context) =>
      _adding ? _form(context) : _invitation();

  Widget _invitation() {
    final state = widget.state;
    return AppEmptyState(
      icon: Icons.qr_code_2_rounded,
      title: '${state.code}\nТехника пока не определена',
      text: _explanation,
      action: state.canAdd && state.categories.isNotEmpty
          ? FilledButton(
              style: appButtonStyle,
              onPressed: () => setState(() => _adding = true),
              child: const Text('Добавить технику'),
            )
          : null,
    );
  }

  Widget _form(BuildContext context) {
    final state = widget.state;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionTitle('Новая техника · ${state.code}'),
          if (state.formError != null) AppErrorBanner(state.formError!),
          AppLabeledField(
            label: 'Название',
            required: true,
            child: AppTextField(
              key: const ValueKey('tag-name'),
              controller: _name,
              hint: 'Например, MacBook Pro 14',
            ),
          ),
          AppLabeledField(
            label: 'Категория',
            required: true,
            child: AppPickerField(
              value: state.categories
                  .where((c) => c.id == _categoryId)
                  .firstOrNull
                  ?.name,
              placeholder: 'Выберите',
              onTap: _pickCategory,
            ),
          ),
          AppLabeledField(
            label: 'Серийный номер',
            child: AppTextField(
              controller: _serial,
              hint: 'S/N с корпуса',
              capitalize: false,
            ),
          ),
          AppLabeledField(
            label: 'Статус',
            child: InventoryChoice<String>(
              options: [for (final s in state.statuses) (s.value, s.label)],
              isSelected: (v) => v == _status,
              onTap: (v) => setState(() => _status = v),
              colorOf: inventoryStatusColor,
            ),
          ),
          AppSheetFooterButtons(
            primaryLabel: 'Сохранить',
            busy: state.saving,
            onSecondary: () => setState(() => _adding = false),
            onPrimary: () => context.read<InventoryTagCubit>().create(
              name: _name.text,
              categoryId: _categoryId,
              serialNumber: _serial.text,
              status: _status,
            ),
          ),
        ],
      ),
    );
  }
}
