import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/equipment_score.dart';
import '../../domain/inventory_card.dart';
import '../../domain/inventory_logic.dart';
import '../../domain/inventory_models.dart';
import '../../domain/laptop_ram.dart';
import '../../domain/monitor_specs.dart';
import '../bloc/inventory_cubit.dart';
import '../inventory_files.dart';
import '../inventory_ui.dart';
import '../pages/inventory_scan_page.dart';
import 'inventory_item_form.dart';
import 'inventory_people_sheet.dart';

class InventoryItemSheet extends StatefulWidget {
  const InventoryItemSheet({
    super.key,
    required this.item,
    required this.files,
    this.scan = openInventoryScanner,
  });

  final InventoryItem item;
  final InventoryFiles files;
  final InventoryScan scan;

  @override
  State<InventoryItemSheet> createState() => _InventoryItemSheetState();
}

class _InventoryItemSheetState extends State<InventoryItemSheet> {
  late InventoryItem _item = widget.item;
  String? _busy;
  String? _error;
  String? _notice;

  bool _start(String action) {
    if (_busy != null || !mounted) return false;
    setState(() {
      _busy = action;
      _error = null;
      _notice = null;
    });
    return true;
  }

  Future<void> _change(
    String action,
    Future<InventoryResult<InventoryItem>> Function() run,
  ) async {
    if (!_start(action)) return;
    final result = await run();
    if (!mounted) return;
    setState(() {
      _busy = null;
      _error = result.error;
      _item = result.value ?? _item;
    });
  }

  Future<void> _assign() async {
    final cubit = context.inventory;
    final person = await pickInventoryPerson(
      context,
      title: 'Закрепить за сотрудником',
      subtitle: '${_item.name} (инв. ${_item.inventoryNumber})',
      people: cubit.state.people,
    );
    if (person == null) return;
    await _change('assign', () => cubit.assign(_item.uuid, person.id));
  }

  Future<void> _edit() async {
    final saved = await showInventorySheet<InventoryItem>(
      context,
      InventoryItemForm(files: widget.files, item: _item, scan: widget.scan),
      expand: true,
      enableDrag: false,
    );
    if (saved == null || !mounted) return;
    setState(() {
      _item = saved;
      _error = null;
    });
  }

  Future<void> _delete() async {
    final cubit = context.inventory;
    final confirmed = await showAppConfirmSheet(
      context: context,
      title: 'Удалить позицию?',
      message: 'Эту позицию нельзя будет восстановить.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!confirmed || !_start('delete')) return;
    final error = await cubit.deleteItem(_item.uuid);
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _busy = null;
      _error = error;
    });
  }

  Future<void> _download() async {
    final cubit = context.inventory;
    final format = await showAppActionSheet<InventoryCardFormat>(
      context: context,
      title: 'Скачать карточку',
      caption: _item.inventoryNumber,
      icon: Icons.download_rounded,
      actions: [
        for (final (format, icon) in const [
          (InventoryCardFormat.pdf, Icons.picture_as_pdf_outlined),
          (InventoryCardFormat.docx, Icons.description_outlined),
          (InventoryCardFormat.txt, Icons.notes_rounded),
        ])
          AppSheetActionItem(
            value: format,
            icon: icon,
            label: format.label,
            hint: format.hint,
          ),
      ],
    );
    if (format == null || !_start('download')) return;
    final result = await cubit.exportCard(_item, format);
    final document = result.value;
    var error = result.error;
    var saved = false;
    if (document != null) {
      try {
        saved = await widget.files.save(document);
      } catch (_) {
        error = 'Не удалось сохранить карточку';
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = null;
      _error = error;
      _notice = saved ? 'Карточка сохранена' : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<InventoryCubit>().state;
    final cubit = context.inventory;
    final category = state.category(_item.categoryId)?.name;
    final canEdit = state.access.canEdit;
    return AppSheetLayout(
      bodyPadding: const EdgeInsets.all(14),
      header: AppSheetHeader(
        icon: Icons.devices_other_rounded,
        caption: _item.inventoryNumber,
        title: _item.name,
        onClose: () => Navigator.of(context).maybePop(),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) AppErrorBanner(_error!),
          if (_item.photoPath != null) ...[
            _Photo(path: _item.photoPath!),
            const SizedBox(height: 12),
          ],
          _StatusLine(
            item: _item,
            statusLabel: state.statusLabel(_item.status),
            ram: laptopRamHint(_item, category),
          ),
          const SizedBox(height: 14),
          _Actions(
            busy: _busy,
            items: [
              if (canEdit) ...[
                _Action('edit', Icons.edit_outlined, 'Изменить', _edit),
                if (_item.assignedTo == null)
                  _Action(
                    'assign',
                    Icons.person_add_alt_1_outlined,
                    'Закрепить',
                    _assign,
                  )
                else
                  _Action(
                    'assign',
                    Icons.person_remove_outlined,
                    'Открепить',
                    () => _change('assign', () => cubit.unassign(_item.uuid)),
                  ),
              ],
              _Action('download', Icons.download_rounded, 'Скачать', _download),
              if (canEdit) ...[
                _Action(
                  'archive',
                  _item.archived
                      ? Icons.unarchive_outlined
                      : Icons.archive_outlined,
                  _item.archived ? 'Вернуть' : 'В архив',
                  () => _change(
                    'archive',
                    () => cubit.setArchived(_item.uuid, !_item.archived),
                  ),
                ),
                _Action(
                  'delete',
                  Icons.delete_outline_rounded,
                  'Удалить',
                  _delete,
                  danger: true,
                ),
              ],
            ],
          ),
          if (_notice != null) ...[
            const SizedBox(height: 10),
            AppHint(_notice!),
          ],
          const SizedBox(height: 14),
          _Facts(
            item: _item,
            category: category,
            assignee: state.person(_item.assignedTo)?.label,
          ),
          _Notes(item: _item, category: category),
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.path});

  final String path;

  void _open(BuildContext context) {
    final cubit = context.inventory;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (dialog) => BlocProvider.value(
        value: cubit,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(
                  child: InventoryPhoto(
                    path: path,
                    fit: BoxFit.contain,
                    placeholder: const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  onPressed: () => Navigator.pop(dialog),
                  tooltip: 'Закрыть',
                  color: Colors.white,
                  icon: const AppIcon(Icons.close_rounded),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: Material(
      color: context.invFill,
      child: InkWell(
        onTap: () => _open(context),
        child: SizedBox(
          height: 190,
          child: InventoryPhoto(
            path: path,
            fit: BoxFit.contain,
            cacheWidth: 1200,
            placeholder: const Center(child: AppHint('Загрузка фото…')),
          ),
        ),
      ),
    ),
  );
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.item,
    required this.statusLabel,
    required this.ram,
  });

  final InventoryItem item;
  final String statusLabel;
  final String? ram;

  @override
  Widget build(BuildContext context) {
    final score = item.score();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            inventoryStatusTag(item.status, statusLabel),
            if (score != null) InventoryScoreTag(score: score),
            if (item.archived)
              const AppTag(
                label: 'В архиве',
                color: inventoryMutedColor,
                icon: Icons.archive_outlined,
              ),
            if (ram != null)
              const AppTag(
                label: 'Можно добавить ОЗУ',
                color: inventoryRamColor,
                icon: Icons.memory_rounded,
              ),
          ],
        ),
        if (ram != null) ...[const SizedBox(height: 8), AppHint(ram!)],
      ],
    );
  }
}

class _Action {
  const _Action(
    this.id,
    this.icon,
    this.label,
    this.onTap, {
    this.danger = false,
  });

  final String id;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
}

class _Actions extends StatelessWidget {
  const _Actions({required this.items, required this.busy});

  final List<_Action> items;
  final String? busy;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (index, action) in items.indexed) ...[
        if (index > 0) const SizedBox(width: 6),
        Expanded(child: _button(context, action)),
      ],
    ],
  );

  Widget _button(BuildContext context, _Action action) {
    final scheme = context.invScheme;
    final ink = action.danger ? scheme.error : scheme.primary;
    return Material(
      color: ink.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy == null ? action.onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox.square(
                dimension: 22,
                child: busy == action.id
                    ? Padding(
                        padding: const EdgeInsets.all(2),
                        child: AppSpinner(strokeWidth: 2, color: ink),
                      )
                    : AppIcon(action.icon, size: 21, color: ink),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  action.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 0,
                    fontWeight: FontWeight.w600,
                    color: action.danger ? scheme.error : scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({
    required this.item,
    required this.category,
    required this.assignee,
  });

  final InventoryItem item;
  final String? category;
  final String? assignee;

  @override
  Widget build(BuildContext context) {
    final scheme = context.invScheme;
    final score = item.score();
    final serial = item.serialNumber.trim();
    final rows = <(String, String, String?)>[
      ('Категория', category ?? '—', null),
      (
        'Оценка техники',
        score == null ? '—' : '${score.short} · ${score.tier.summary}',
        score == null
            ? null
            : score.exact
            ? 'по дате покупки'
            : 'приблизительно, дата покупки не указана',
      ),
      ('Серийный номер', serial.isEmpty ? '—' : serial, null),
      (
        'Закреплено за',
        assignee ?? (item.assignedTo == null ? '—' : 'Закреплено'),
        item.assignedAt == null ? null : 'с ${inventoryDate(item.assignedAt)}',
      ),
      ('Дата покупки', inventoryDate(item.purchaseDate), null),
      ('Гарантия до', inventoryDate(item.warrantyUntil), null),
      ('Добавлена', inventoryDate(item.createdAt), null),
      ('Обновлена', inventoryDate(item.updatedAt), null),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 12,
                endIndent: 12,
                color: scheme.outlineVariant.withValues(alpha: 0.6),
              ),
            _Fact(label: row.$1, value: row.$2, hint: row.$3),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, required this.hint});

  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final scheme = context.invScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  value,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                if (hint != null) AppHint(hint!),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes({required this.item, required this.category});

  final InventoryItem item;
  final String? category;

  @override
  Widget build(BuildContext context) {
    final monitor = isMonitorCategory(category)
        ? parseMonitorDescription(item.description)
        : null;
    final chips = monitor?.specs.summary ?? const <String>[];
    final withoutVesa = monitor?.specs.vesa == false;
    final notes = (monitor?.notes ?? item.description).trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (chips.isNotEmpty || withoutVesa) ...[
          const SizedBox(height: 12),
          const AppSectionTitle('Характеристики монитора'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final chip in chips)
                AppTag(label: chip, color: context.invScheme.primary),
            ],
          ),
          if (withoutVesa) ...[
            const SizedBox(height: 8),
            const AppHint('Без крепления VESA'),
          ],
        ],
        if (notes.isNotEmpty) ...[
          const SizedBox(height: 12),
          const AppSectionTitle('Описание / Заметки'),
          SelectableText(
            notes,
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              fontWeight: FontWeight.w500,
              color: context.invScheme.onSurface,
            ),
          ),
        ],
      ],
    );
  }
}
