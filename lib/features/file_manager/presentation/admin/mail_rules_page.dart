import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_admin_logic.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';

typedef _Cubit = FilesLoadCubit<MailRules>;
typedef _State = FilesLoadState<MailRules>;

class MailRulesPage extends StatefulWidget {
  const MailRulesPage({super.key, required this.env, required this.directory});

  final FilesEnv env;
  final FilesDirectory directory;

  @override
  State<MailRulesPage> createState() => _MailRulesPageState();
}

class _MailRulesPageState extends State<MailRulesPage> {
  late final _cubit = _Cubit(widget.env.admin.mailRules)..load();
  bool _busy = false;

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    await filesAct(context, _cubit.run(action), done);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _edit(MailRules rules, [MailRule? rule]) async {
    final saved = await showAppSheet<bool>(
      context: context,
      builder: (_) => MailRuleSheet(
        env: widget.env,
        directory: widget.directory,
        canShare: rules.canShare,
        rule: rule,
      ),
    );
    if (saved != true || !mounted) return;
    context.showAppMessage('Правило сохранено');
    await _cubit.load();
  }

  Future<void> _menu(MailRules rules, MailRule rule) async {
    final action = await showAppActionSheet<int>(
      context: context,
      title: mailMatchLabel(rule.match),
      icon: Icons.mail_outline_rounded,
      actions: [
        const AppSheetActionItem(
          value: 0,
          icon: Icons.edit_outlined,
          label: 'Изменить правило',
        ),
        AppSheetActionItem(
          value: 1,
          icon: rule.enabled
              ? Icons.pause_circle_outline_rounded
              : Icons.play_circle_outline_rounded,
          label: rule.enabled ? 'Выключить' : 'Включить',
        ),
        const AppSheetActionItem(
          value: 2,
          icon: Icons.delete_outline_rounded,
          label: 'Удалить правило',
          danger: true,
        ),
      ],
    );
    if (!mounted) return;
    switch (action) {
      case 0:
        await _edit(rules, rule);
      case 1:
        await _run(
          () => widget.env.admin.switchMailRule(rule.id, on: !rule.enabled),
          rule.enabled ? 'Правило выключено' : 'Правило включено',
        );
      case 2:
        final sure = await showAppConfirmSheet(
          context: context,
          title: 'Удалить правило?',
          message:
              'Правило для «${joinFacts([rule.match, rule.subject])}». Уже '
              'сохранённые письма останутся в деле.',
          confirmLabel: 'Удалить правило',
          icon: Icons.delete_outline_rounded,
          danger: true,
        );
        if (sure && mounted) {
          await _run(
            () => widget.env.admin.deleteMailRule(rule.id),
            'Правило удалено',
          );
        }
    }
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<_Cubit, _State>(
    bloc: _cubit,
    builder: (context, state) {
      final data = state.data;
      final rules = data?.rules ?? const <MailRule>[];
      final rows = <Widget>[
        if (data != null)
          for (final (title, empty, shared) in const [
            ('Мои правила', 'Пока нет своих правил', false),
            ('Общие правила', 'Общих правил нет', true),
          ]) ...[
            const SizedBox(height: 16),
            AppSectionTitle(title),
            if (rules.every((rule) => rule.shared != shared)) AppHint(empty),
            for (final rule in rules)
              if (rule.shared == shared) _rule(data, rule),
          ],
      ];
      return FilesScaffold(
        title: 'Правила почты',
        actions: [
          IconButton(
            tooltip: 'Добавить правило',
            onPressed: data == null ? null : () => _edit(data),
            icon: const AppIcon(Icons.add_rounded),
          ),
        ],
        child: FilesList(
          loading: state.loading,
          error: state.error,
          onRefresh: _cubit.load,
          count: rows.length,
          header: [
            const SizedBox(height: 10),
            const AppHint(
              'Письма сохраняются в дело сами — сервер проверяет почту каждые '
              '5 минут, Outlook можно не открывать. Правило срабатывает по '
              'отправителю, по словам в теме или по обоим условиям сразу.',
            ),
            if (data != null) ..._box(data),
            const AppHint(
              'Если подходит несколько правил, срабатывает самое точное: ваше '
              'раньше общего, с темой раньше без темы, точный адрес раньше '
              'домена.',
            ),
          ],
          empty: const SizedBox.shrink(),
          builder: (_, index) => rows[index],
        ),
      );
    },
  );

  List<Widget> _box(MailRules data) {
    final box = data.box;
    final on = box?.enabled ?? false;
    return [
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: on,
        title: const Text('Автосохранение моей почты'),
        subtitle: AppHint(
          on
              ? 'Включено для ${box!.email}. Сохранено писем: ${box.filed}. '
                    'Последняя проверка: '
                    '${box.lastRunAt == null ? '—' : fileDate(box.lastRunAt)}.'
              : 'Выключено: сервер не читает вашу почту. После включения '
                    'правила начнут работать для новых писем — старые письма '
                    'не трогаются.',
        ),
        onChanged: _busy
            ? null
            : (value) => _run(
                () => widget.env.admin.autofile(on: value),
                value ? 'Автосохранение включено' : 'Автосохранение выключено',
              ),
      ),
      if (on && box!.lastError.isNotEmpty) AppHint(box.lastError, error: true),
      if (!data.serverReady)
        const AppHint(
          'Сервер ещё не настроен для чтения почты (Microsoft 365) — правила '
          'начнут работать после настройки администратором.',
          error: true,
        ),
      const SizedBox(height: 8),
    ];
  }

  Widget _rule(MailRules data, MailRule rule) => FileRow(
    key: ValueKey('mail-rule-${rule.id}'),
    leading: const FileBadge(kind: FileKind.email),
    title: mailMatchLabel(rule.match),
    faded: !rule.enabled,
    subtitleLines: 8,
    subtitle: [
      if (rule.subject.isNotEmpty)
        'Тема: ${mailWords(rule.subject).map((word) => '«$word»').join(' или ')}',
      joinFacts([rule.matterCode, rule.matterName]),
      rule.folderPath.isEmpty ? defaultMailFolder : rule.folderPath,
      joinFacts([
        'Сохранено: ${rule.hits}',
        if (rule.lastHitAt != null) fileDate(rule.lastHitAt),
        if (rule.shared && rule.ownerName.isNotEmpty)
          'создал ${rule.ownerName}',
      ]),
    ].where((line) => line.isNotEmpty).join('\n'),
    tags: [if (!rule.enabled) const AppTag(label: 'Выкл.', color: filesGray)],
    onTap: rule.canEdit ? () => _edit(data, rule) : null,
    trailing: rule.canEdit
        ? RowButton(
            icon: Icons.more_vert_rounded,
            tooltip: 'Действия: ${mailMatchLabel(rule.match)}',
            onPressed: () => _menu(data, rule),
          )
        : null,
  );
}

class MailRuleSheet extends StatefulWidget {
  const MailRuleSheet({
    super.key,
    required this.env,
    required this.directory,
    required this.canShare,
    this.rule,
  });

  final FilesEnv env;
  final FilesDirectory directory;
  final bool canShare;
  final MailRule? rule;

  @override
  State<MailRuleSheet> createState() => _MailRuleSheetState();
}

class _MailRuleSheetState extends State<MailRuleSheet> {
  late final _match = TextEditingController(text: widget.rule?.match);
  late final _subject = TextEditingController(text: widget.rule?.subject);
  late bool _shared = widget.rule?.shared ?? false;
  late String _matterId = widget.rule?.matterId ?? '';
  late String _matterName = joinFacts([
    widget.rule?.matterCode ?? '',
    widget.rule?.matterName ?? '',
  ]);
  late String? _folderId = widget.rule?.folderId;
  late String _folderPath = widget.rule?.folderPath ?? '';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _match.dispose();
    _subject.dispose();
    super.dispose();
  }

  bool get _condition =>
      _match.text.trim().isNotEmpty || mailWords(_subject.text).isNotEmpty;

  Future<void> _pickMatter() async {
    final matter = await pickMatter(
      context,
      mailMatters(widget.directory, shared: _shared, selected: _matterId),
      title: 'Сохранять в дело',
    );
    if (matter == null || !mounted) return;
    setState(() {
      if (matter.id != _matterId) {
        _folderId = null;
        _folderPath = '';
      }
      _matterId = matter.id;
      _matterName = joinFacts([matter.code, matter.name]);
    });
  }

  Future<void> _pickFolder() async {
    if (_matterId.isEmpty) {
      setState(() => _error = 'Сначала выберите дело');
      return;
    }
    final List<FolderPlace> places;
    try {
      final view = await widget.env.matters.browse(_matterId, null);
      places = folderPlaces(
        view.folders,
        root: 'По умолчанию — $defaultMailFolder / ваше имя',
      );
    } catch (e) {
      if (mounted) setState(() => _error = userErrorText(e));
      return;
    }
    if (!mounted) return;
    final place = await pickFolderPlace(context, places, title: 'Папка');
    if (place == null || !mounted) return;
    setState(() {
      _folderId = place.id;
      _folderPath = place.id == null ? '' : place.label;
    });
  }

  Future<void> _save() async {
    if (!_condition || _matterId.isEmpty) {
      setState(
        () => _error =
            'Укажите отправителя, слова из темы или оба условия, затем дело.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.env.admin.saveMailRule((
        id: widget.rule?.id,
        match: _match.text.trim(),
        subject: _subject.text.trim(),
        matterId: _matterId,
        folderId: _folderId,
        shared: _shared,
      ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = userErrorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.rule != null;
    final match = _match.text.trim();
    final domain = suggestedDomain(match);
    final words = mailWords(
      _subject.text,
    ).map((word) => '«$word»').join(' или ');
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.mail_outline_rounded,
        title: editing ? 'Изменение правила' : 'Новое правило',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error case final error?) AppErrorBanner(error),
          AppLabeledField(
            label: 'Отправитель',
            child: AppTextField(
              controller: _match,
              hint: 'ivan@client.com или client.com — пусто = любой',
              keyboard: TextInputType.emailAddress,
              capitalize: false,
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (domain != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _match.text = '@$domain'),
                child: Text('Сохранять письма всех сотрудников @$domain'),
              ),
            ),
          AppLabeledField(
            label: 'Тема содержит',
            child: AppTextField(
              controller: _subject,
              hint: 'invoice, счёт — через запятую, необязательно',
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (widget.canShare && !editing)
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _shared,
              title: const Text('Общее правило — для всех сотрудников'),
              onChanged: (value) => setState(() => _shared = value),
            ),
          AppLabeledField(
            label: 'Сохранять в дело',
            required: true,
            child: AppPickerField(
              value: _matterId.isEmpty ? null : _matterName,
              placeholder: 'Выберите дело',
              onTap: _pickMatter,
            ),
          ),
          AppLabeledField(
            label: 'Папка',
            child: AppPickerField(
              value: _folderId == null ? null : _folderPath,
              placeholder: 'По умолчанию — $defaultMailFolder',
              onTap: _pickFolder,
              onClear: _folderId == null
                  ? null
                  : () => setState(() {
                      _folderId = null;
                      _folderPath = '';
                    }),
            ),
          ),
          if (_condition && _matterId.isNotEmpty)
            AppHint(
              'Письма от ${match.isEmpty ? 'любого отправителя' : match}'
              '${words.isEmpty ? '' : ' с темой $words'} → $_matterName / '
              '${_folderPath.isEmpty ? defaultMailFolder : _folderPath}',
            ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: editing ? 'Сохранить изменения' : 'Добавить правило',
        busy: _busy,
        onPrimary: _save,
        secondaryLabel: 'Отмена',
      ),
    );
  }
}
