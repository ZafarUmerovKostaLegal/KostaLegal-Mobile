import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/equipment_score.dart';
import '../../domain/inventory_logic.dart';
import '../../domain/inventory_models.dart';
import '../../domain/monitor_specs.dart';
import '../bloc/inventory_cubit.dart';
import '../inventory_files.dart';
import '../inventory_ui.dart';
import '../pages/inventory_scan_page.dart';
import 'inventory_category_picker.dart';

const _yesNo = [(true, 'Да'), (false, 'Нет')];

class InventoryItemForm extends StatefulWidget {
  const InventoryItemForm({
    super.key,
    required this.files,
    this.item,
    this.scan = openInventoryScanner,
  });

  final InventoryFiles files;
  final InventoryItem? item;
  final InventoryScan scan;

  @override
  State<InventoryItemForm> createState() => _InventoryItemFormState();
}

class _InventoryItemFormState extends State<InventoryItemForm> {
  late final InventoryItem? _origin = widget.item;
  late final MonitorDescription _parsed = _keepsSpecs(_origin?.categoryId)
      ? parseMonitorDescription(_origin?.description)
      : MonitorDescription(notes: _origin?.description ?? '');

  late final _name = TextEditingController(text: _origin?.name);
  late final _number = TextEditingController(text: _origin?.inventoryNumber);
  late final _serial = TextEditingController(text: _origin?.serialNumber);
  late final _notes = TextEditingController(text: _parsed.notes);
  late final _diagonal = TextEditingController(text: _parsed.specs.diagonal);
  late final _resolution = TextEditingController(
    text: _parsed.specs.resolution,
  );
  late final _refresh = TextEditingController(text: _parsed.specs.refresh);
  late final List<TextEditingController> _controllers = [
    _name,
    _number,
    _serial,
    _notes,
    _diagonal,
    _resolution,
    _refresh,
  ];
  final _scroll = ScrollController();

  late int? _categoryId =
      _origin?.categoryId ?? context.inventory.state.filters.categoryId;
  late String? _class = equipmentTierByCode(_origin?.equipmentClass)?.code;
  late String _status = _origin?.status ?? 'in_stock';
  late DateTime? _purchase = _origin?.purchaseDate;
  late DateTime? _warranty = _origin?.warrantyUntil;
  late String _panel = _parsed.specs.panel;
  late Set<String> _ports = {..._parsed.specs.ports};
  late bool? _vesa = _parsed.specs.vesa;
  late bool? _curved = _parsed.specs.curved;
  InventoryLocalFile? _photo;
  String? _error;
  bool _busy = false;
  late final List<Object?> _initial;

  List<Object?> get _snapshot => [
    for (final c in _controllers) c.text,
    _categoryId,
    _class,
    _status,
    _purchase,
    _warranty,
    _panel,
    (_ports.toList()..sort()).join(),
    _vesa,
    _curved,
    _photo,
  ];

  bool get _dirty {
    final now = _snapshot;
    return _initial.indexed.any((e) => now[e.$1] != e.$2);
  }

  bool _isMonitor(int? categoryId) =>
      isMonitorCategory(context.inventory.state.category(categoryId)?.name);

  bool _keepsSpecs(int? categoryId) =>
      _isMonitor(categoryId) ||
      context.inventory.state.category(categoryId) == null;

  @override
  void initState() {
    super.initState();
    _initial = _snapshot;
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_busy) return;
    if (_dirty) {
      final leave = await showAppConfirmSheet(
        context: context,
        title: 'Закрыть без сохранения?',
        message: 'Введённые данные пропадут.',
        confirmLabel: 'Закрыть',
        cancelLabel: 'Остаться',
        danger: true,
      );
      if (!leave) return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickCategory() async {
    final id = await pickInventoryCategory(
      context,
      categories: context.inventory.state.categories,
      selectedId: _categoryId,
    );
    if (id != null && mounted) setState(() => _categoryId = id);
  }

  Future<void> _pickDate(
    DateTime? current,
    ValueChanged<DateTime> onPicked,
  ) async {
    final now = DateTime.now();
    final date = await showAppDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(1990),
      lastDate: DateTime(now.year + 20),
    );
    if (date != null && mounted) setState(() => onPicked(date));
  }

  Future<void> _pickPhoto() async {
    final InventoryLocalFile? file;
    try {
      file = await widget.files.pickImage();
    } catch (_) {
      if (mounted) _fail('Не удалось открыть выбор фото');
      return;
    }
    if (file == null || !mounted) return;
    final problem = inventoryPhotoError(file);
    if (problem != null) {
      _fail(problem);
      return;
    }
    setState(() {
      _error = null;
      _photo = file;
    });
  }

  Future<void> _scan() async {
    final code = await widget.scan(context);
    if (code != null && mounted) _number.text = code;
  }

  void _fail(String message) {
    setState(() {
      _busy = false;
      _error = message;
    });
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  String get _description {
    final notes = _notes.text.trim();
    if (!_keepsSpecs(_categoryId)) return notes;
    final specs = MonitorSpecs(
      diagonal: _diagonal.text,
      resolution: _resolution.text,
      refresh: _refresh.text,
      panel: _panel,
      ports: [
        for (final port in monitorPorts)
          if (_ports.contains(port)) port,
        for (final port in _ports)
          if (!monitorPorts.contains(port)) port,
      ],
      vesa: _vesa,
      curved: _curved,
    );
    return specs.isEmpty ? notes : formatMonitorDescription(specs, notes);
  }

  Future<void> _save() async {
    final problem = inventoryDraftError(
      name: _name.text,
      categoryId: _categoryId,
      inventoryNumber: _number.text,
    );
    if (problem != null) {
      _fail(problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await context.inventory.saveItem(
      InventoryItemDraft(
        name: _name.text,
        categoryId: _categoryId!,
        inventoryNumber: _number.text,
        description: _description,
        serialNumber: _serial.text,
        equipmentClass: _class,
        status: _status,
        purchaseDate: _purchase,
        warrantyUntil: _warranty,
        photo: _photo,
      ),
      uuid: _origin?.uuid,
    );
    if (!mounted) return;
    final error = result.error;
    if (error == null) {
      Navigator.pop(context, result.value);
    } else {
      _fail(error);
    }
  }

  String get _scoreHint {
    final age = equipmentAgeYears(_purchase);
    if (age != null) {
      final score = equipmentScoreFromAge(age);
      return 'По дате покупки — $score / $equipmentScoreMax '
          '(${equipmentScoreTier(score).summary}). '
          'Эта оценка и показывается в списке.';
    }
    final tier = equipmentTierByCode(_class);
    return tier == null
        ? '10 — новая техника, 1 — к списанию. '
              'Точный балл считается по дате покупки.'
        : '${tier.range} из 10 — ${tier.summary}. '
              'Укажите дату покупки, чтобы балл считался точно.';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<InventoryCubit>().state;
    final monitor = _isMonitor(_categoryId);
    final isNew = _origin == null;
    return ListenableBuilder(
      listenable: Listenable.merge(_controllers),
      builder: (context, child) => PopScope(
        canPop: !_dirty && !_busy,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _close();
        },
        child: child!,
      ),
      child: AppSheetLayout(
        scrollable: false,
        bodyPadding: EdgeInsets.zero,
        header: AppSheetHeader(
          icon: isNew ? Icons.add_rounded : Icons.edit_outlined,
          caption: _origin?.inventoryNumber ?? 'Инвентаризация',
          title: isNew ? 'Новая позиция' : 'Редактировать позицию',
          onClose: _close,
        ),
        body: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) AppErrorBanner(_error!),
              AppLabeledField(
                label: 'Название',
                required: true,
                child: AppTextField(
                  key: const ValueKey('inventory-name'),
                  controller: _name,
                  hint: monitor
                      ? 'Например, Dell UltraSharp 27'
                      : 'Например, MacBook Pro 14',
                ),
              ),
              AppLabeledField(
                label: 'Категория',
                required: true,
                child: AppPickerField(
                  value: state.category(_categoryId)?.name,
                  placeholder: 'Выберите',
                  onTap: _pickCategory,
                ),
              ),
              AppLabeledField(
                label: 'Инв. номер',
                required: true,
                child: AppTextField(
                  key: const ValueKey('inventory-number'),
                  controller: _number,
                  hint: 'Уникальный номер',
                  capitalize: false,
                  suffix: IconButton(
                    onPressed: _scan,
                    tooltip: 'Сканировать QR',
                    icon: const AppIcon(
                      Icons.qr_code_scanner_rounded,
                      size: 21,
                    ),
                  ),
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
              if (monitor) ..._monitorFields(),
              const AppSectionTitle('Возраст и гарантия'),
              _Pair(
                AppLabeledField(
                  label: 'Дата покупки',
                  child: _dateField(
                    _purchase,
                    (date) => _purchase = date,
                    clearable: _origin?.purchaseDate == null,
                  ),
                ),
                AppLabeledField(
                  label: 'Гарантия до',
                  child: _dateField(
                    _warranty,
                    (date) => _warranty = date,
                    clearable: _origin?.warrantyUntil == null,
                  ),
                ),
              ),
              AppLabeledField(
                label: 'Оценка по 10-балльной шкале',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InventoryChoice<String>(
                      options: [
                        for (final t in equipmentTiers) (t.code, t.range),
                      ],
                      isSelected: (v) => v == _class,
                      onTap: (v) =>
                          setState(() => _class = _class == v ? null : v),
                      colorOf: inventoryTierColor,
                    ),
                    const SizedBox(height: 8),
                    AppHint(_scoreHint),
                  ],
                ),
              ),
              AppLabeledField(
                label: monitor ? 'Дополнительные заметки' : 'Описание',
                child: AppTextField(
                  key: const ValueKey('inventory-notes'),
                  controller: _notes,
                  hint: 'Модель, комплектация, заметки…',
                  lines: 3,
                ),
              ),
              AppLabeledField(
                label: 'Фото',
                child: _PhotoField(
                  photo: _photo,
                  currentPath: _origin?.photoPath,
                  onPick: _pickPhoto,
                  onRemove: () => setState(() => _photo = null),
                ),
              ),
            ],
          ),
        ),
        footer: AppSheetFooterButtons(
          primaryLabel: 'Сохранить',
          onPrimary: _save,
          onSecondary: _close,
          busy: _busy,
        ),
      ),
    );
  }

  Widget _dateField(
    DateTime? value,
    ValueChanged<DateTime?> onChanged, {
    required bool clearable,
  }) => AppPickerField(
    value: value == null ? null : inventoryDate(value),
    placeholder: 'Не указана',
    icon: Icons.calendar_today_outlined,
    onTap: () => _pickDate(value, onChanged),
    onClear: clearable ? () => setState(() => onChanged(null)) : null,
  );

  List<Widget> _monitorFields() => [
    const AppSectionTitle('Характеристики монитора'),
    _Pair(
      AppLabeledField(
        label: 'Диагональ, дюймы',
        child: AppTextField(
          controller: _diagonal,
          hint: '27',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
        ),
      ),
      AppLabeledField(
        label: 'Частота, Гц',
        child: AppTextField(
          controller: _refresh,
          hint: '60 / 144',
          keyboard: TextInputType.number,
        ),
      ),
    ),
    AppLabeledField(
      label: 'Разрешение',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
            controller: _resolution,
            hint: '2560×1440',
            capitalize: false,
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: _resolution,
            builder: (context, _) => InventoryChoice<String>(
              options: [for (final r in monitorResolutions) (r, r)],
              isSelected: (v) => v == _resolution.text.trim(),
              onTap: (v) => _resolution.text = v,
            ),
          ),
        ],
      ),
    ),
    AppLabeledField(
      label: 'Тип панели',
      child: InventoryChoice<String>(
        options: [for (final p in monitorPanels) (p, p)],
        isSelected: (v) => v == _panel,
        onTap: (v) => setState(() => _panel = _panel == v ? '' : v),
      ),
    ),
    AppLabeledField(
      label: 'Разъёмы',
      child: InventoryChoice<String>(
        options: [for (final p in monitorPorts) (p, p)],
        isSelected: _ports.contains,
        onTap: (v) => setState(
          () => _ports = _ports.contains(v)
              ? ({..._ports}..remove(v))
              : {..._ports, v},
        ),
      ),
    ),
    _Pair(
      AppLabeledField(
        label: 'Крепление VESA',
        child: InventoryChoice<bool>(
          options: _yesNo,
          isSelected: (v) => v == _vesa,
          onTap: (v) => setState(() => _vesa = _vesa == v ? null : v),
        ),
      ),
      AppLabeledField(
        label: 'Изогнутый экран',
        child: InventoryChoice<bool>(
          options: _yesNo,
          isSelected: (v) => v == _curved,
          onTap: (v) => setState(() => _curved = _curved == v ? null : v),
        ),
      ),
    ),
  ];
}

class _Pair extends StatelessWidget {
  const _Pair(this.left, this.right);

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: left),
      const SizedBox(width: 10),
      Expanded(child: right),
    ],
  );
}

class _PhotoField extends StatelessWidget {
  const _PhotoField({
    required this.photo,
    required this.currentPath,
    required this.onPick,
    required this.onRemove,
  });

  final InventoryLocalFile? photo;
  final String? currentPath;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  Widget _preview(BuildContext context) {
    final empty = Center(
      child: AppIcon(
        Icons.add_a_photo_outlined,
        size: 24,
        color: context.invScheme.onSurfaceVariant,
      ),
    );
    final picked = photo;
    if (picked != null) {
      return Image.file(
        File(picked.path),
        fit: BoxFit.cover,
        cacheWidth: 220,
        errorBuilder: (_, _, _) => empty,
      );
    }
    final path = currentPath;
    return path == null
        ? empty
        : InventoryPhoto(path: path, placeholder: empty, cacheWidth: 220);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.invScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPick,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              SizedBox.square(
                dimension: 72,
                child: ColoredBox(
                  color: context.invFill,
                  child: _preview(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      photo?.name ??
                          (currentPath == null
                              ? 'Добавить фото'
                              : 'Заменить фото'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AppHint('PNG, JPG до 10 МБ'),
                    ),
                  ],
                ),
              ),
              if (photo != null)
                IconButton(
                  onPressed: onRemove,
                  tooltip: 'Убрать фото',
                  icon: const AppIcon(Icons.close_rounded, size: 20),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
