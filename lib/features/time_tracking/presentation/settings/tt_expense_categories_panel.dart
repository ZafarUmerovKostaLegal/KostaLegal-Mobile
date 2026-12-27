import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_catalog.dart';
import '../../domain/repositories/tt_settings_repository.dart';
import '../../time_tracking_composition.dart';
import 'settings_widgets.dart';

class TtExpenseCategoriesPanel extends StatefulWidget {
  const TtExpenseCategoriesPanel({
    super.key,
    required this.canManage,
    this.repository,
  });

  final bool canManage;
  final TtSettingsRepository? repository;

  @override
  State<TtExpenseCategoriesPanel> createState() =>
      _TtExpenseCategoriesPanelState();
}

class _TtExpenseCategoriesPanelState extends State<TtExpenseCategoriesPanel> {
  late final _repo =
      widget.repository ?? TimeTrackingRouteDependencies.of(context).settings;

  List<TtClient> _clients = const [];
  List<TtExpenseCategory> _items = const [];
  TtClient? _client;
  bool _includeArchived = false;
  bool _loadingClients = true;
  bool _loadingItems = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadClients();
  }

  Future<void> _loadClients() async {
    setState(() {
      _loadingClients = true;
      _error = null;
    });
    try {
      final clients = await _repo.listClients();
      if (!mounted) return;
      setState(() {
        _clients = clients;
        _loadingClients = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingClients = false;
        _error = '$e';
      });
    }
  }

  Future<void> _selectClient(TtClient client) async {
    setState(() {
      _client = client;
      _loadingItems = true;
      _items = const [];
    });
    await _reload();
  }

  Future<void> _reload() async {
    final client = _client;
    if (client == null) return;
    setState(() {
      _loadingItems = true;
      _error = null;
    });
    try {
      final items = await _repo.listExpenseCategories(
        client.id,
        includeArchived: _includeArchived,
      );
      if (!mounted) return;
      setState(() {
        _items = items;
        _loadingItems = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingItems = false;
        _error = '$e';
      });
    }
  }

  Future<void> _openEditor({TtExpenseCategory? existing}) async {
    final client = _client;
    if (client == null) return;
    final saved = await showAppSheet<bool>(
      context: context,
      builder: (ctx) => _CategoryEditorSheet(
        canManage: widget.canManage,
        existing: existing,
        onSave: (name, hasUnit, sort, archived) async {
          if (existing == null) {
            await _repo.createExpenseCategory(
              client.id,
              CreateTtExpenseCategoryInput(
                name: name,
                hasUnitPrice: hasUnit,
                sortOrder: sort,
              ),
            );
          } else {
            await _repo.patchExpenseCategory(
              client.id,
              existing.id,
              PatchTtExpenseCategoryInput(
                name: name,
                hasUnitPrice: hasUnit,
                sortOrder: sort,
                isArchived: archived,
              ),
            );
          }
        },
        onDelete: existing == null || !existing.deletable
            ? null
            : () => _repo.deleteExpenseCategory(client.id, existing.id),
      ),
    );
    if (saved == true) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Text(
          'Категории расходов',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Справочник категорий расходов по клиенту.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 12),
        TtSettingsCard(
          child: Column(
            children: [
              InkWell(
                onTap: _loadingClients || _clients.isEmpty
                    ? null
                    : () async {
                        final picked = await showTtPicker<TtClient>(
                          context: context,
                          title: 'Клиент',
                          items: _clients,
                          labelOf: (c) => c.name,
                          selected: _client,
                        );
                        if (picked != null) await _selectClient(picked);
                      },
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Клиент',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    suffixIcon: _loadingClients
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: AppSpinner(strokeWidth: 2),
                            ),
                          )
                        : const AppIcon(Icons.expand_more_rounded),
                  ),
                  child: Text(_client?.name ?? 'Не выбран'),
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Показать архивные'),
                value: _includeArchived,
                onChanged: _client == null
                    ? null
                    : (v) async {
                        setState(() => _includeArchived = v);
                        await _reload();
                      },
              ),
              if (widget.canManage)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _client == null ? null : () => _openEditor(),
                    icon: const AppIcon(Icons.add_rounded),
                    label: const Text('Новая категория'),
                  ),
                ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        if (_client == null)
          ttEmptyState('Выберите клиента')
        else if (_loadingItems)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: AppSpinner()),
          )
        else if (_items.isEmpty)
          ttEmptyState('Нет категорий')
        else
          ..._items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TtListTileCard(
                title: item.name,
                subtitle: [
                  if (item.hasUnitPrice) 'с ценой за единицу',
                  if (item.isArchived) 'архив',
                  if (item.usageCount > 0) 'использований: ${item.usageCount}',
                ].where((e) => e.isNotEmpty).join(' · '),
                onTap: widget.canManage
                    ? () => _openEditor(existing: item)
                    : null,
                trailing: widget.canManage
                    ? IconButton(
                        icon: const AppIcon(Icons.edit_outlined, size: 20),
                        onPressed: () => _openEditor(existing: item),
                      )
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

class _CategoryEditorSheet extends StatefulWidget {
  const _CategoryEditorSheet({
    required this.canManage,
    required this.onSave,
    this.existing,
    this.onDelete,
  });

  final bool canManage;
  final TtExpenseCategory? existing;
  final Future<void> Function(
    String name,
    bool hasUnitPrice,
    int? sortOrder,
    bool? isArchived,
  )
  onSave;
  final Future<void> Function()? onDelete;

  @override
  State<_CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends State<_CategoryEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _sort;
  late bool _hasUnit;
  late bool _archived;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _sort = TextEditingController(text: e?.sortOrder?.toString() ?? '');
    _hasUnit = e?.hasUnitPrice ?? false;
    _archived = e?.isArchived ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _sort.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ttSnack(context, 'Укажите название');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.onSave(
        name,
        _hasUnit,
        int.tryParse(_sort.text.trim()),
        widget.existing == null ? null : _archived,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ttSnack(context, '$e');
      }
    }
  }

  Future<void> _delete() async {
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.delete_outline_rounded,
      caption: 'Настройки',
      title: 'Удалить категорию?',
      message: 'Действие нельзя отменить.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (!ok || widget.onDelete == null) return;
    setState(() => _busy = true);
    try {
      await widget.onDelete!();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ttSnack(context, '$e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.category_outlined,
        caption: 'Категория расходов',
        title: widget.existing == null
            ? 'Новая категория'
            : 'Редактировать категорию',
        onClose: () => Navigator.of(context).maybePop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            enabled: widget.canManage && !_busy,
            decoration: const InputDecoration(
              labelText: 'Название *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _sort,
            enabled: widget.canManage && !_busy,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Порядок (опционально)',
              border: OutlineInputBorder(),
            ),
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Цена за единицу'),
            value: _hasUnit,
            onChanged: widget.canManage && !_busy
                ? (v) => setState(() => _hasUnit = v)
                : null,
          ),
          if (widget.existing != null)
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('В архиве'),
              value: _archived,
              onChanged: widget.canManage && !_busy
                  ? (v) => setState(() => _archived = v)
                  : null,
            ),
        ],
      ),
      footer: AppSheetEditorFooter(
        canSave: widget.canManage,
        busy: _busy,
        onSave: _save,
        onDelete: widget.onDelete == null ? null : _delete,
      ),
    );
  }
}
