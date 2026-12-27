import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_sheet.dart';
import '../domain/todo_logic.dart';
import '../domain/todo_models.dart';
import 'bloc/todo_cubit.dart';

const todoDone = Color(0xFF22C55E);
const todoOutlook = Color(0xFF0F6CBD);

Color todoColor(String? hex, [Color fallback = const Color(0xFF6B7280)]) {
  final raw = hex?.trim().replaceFirst('#', '') ?? '';
  final full = raw.length == 3 ? raw.split('').map((c) => '$c$c').join() : raw;
  final value = full.length == 6 ? int.tryParse(full, radix: 16) : null;
  return value == null ? fallback : Color(0xFF000000 | value);
}

Color onTodoColor(Color color) =>
    color.computeLuminance() > 0.5 ? const Color(0xFF1F2937) : Colors.white;

extension TodoContext on BuildContext {
  ColorScheme get todoScheme => Theme.of(this).colorScheme;
  TodoCubit get todo => read<TodoCubit>();

  void todoMessage(String text) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
}

Future<T?> showTodoSheet<T>(
  BuildContext context,
  Widget child, {
  bool expand = false,
}) {
  final cubit = context.read<TodoCubit>();
  return showAppSheet<T>(
    context: context,
    expand: expand,
    builder: (_) => BlocProvider.value(value: cubit, child: child),
  );
}

String todoDayMonth(DateTime d) => DateFormat('dd.MM').format(d);
String todoTime(DateTime d) => DateFormat('HH:mm').format(d);

String todoFileSize(int? bytes) {
  if (bytes == null || bytes <= 0) return '';
  if (bytes < 1024) return '$bytes Б';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} КБ';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1).replaceFirst('.', ',')} МБ';
}

String todoCount(int n, String one, String few, String many) {
  final tens = n % 100;
  final units = n % 10;
  final word = tens >= 11 && tens <= 14
      ? many
      : units == 1
      ? one
      : units >= 2 && units <= 4
      ? few
      : many;
  return '$n $word';
}

InputDecoration todoField(
  BuildContext context,
  String hint, {
  IconData? icon,
  Widget? suffix,
}) {
  final scheme = context.todoScheme;
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: scheme.surface,
    counterText: '',
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    prefixIcon: icon == null ? null : AppIcon(icon, size: 19),
    prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    suffixIcon: suffix,
    border: border(scheme.outlineVariant),
    enabledBorder: border(scheme.outlineVariant),
    focusedBorder: border(scheme.primary, 1.4),
    hintStyle: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
    ),
  );
}

class TodoSectionTitle extends StatelessWidget {
  const TodoSectionTitle(this.text, {super.key, this.icon, this.trailing});

  final String text;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Row(
        children: [
          if (icon != null) ...[
            AppIcon(icon, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class TodoHint extends StatelessWidget {
  const TodoHint(
    this.text, {
    super.key,
    this.error = false,
    this.center = false,
  });

  final String text;
  final bool error;
  final bool center;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: center ? TextAlign.center : null,
    style: TextStyle(
      fontSize: 12.5,
      height: 1.4,
      fontWeight: FontWeight.w500,
      color: error
          ? context.todoScheme.error
          : context.todoScheme.onSurfaceVariant,
    ),
  );
}

class TodoEmpty extends StatelessWidget {
  const TodoEmpty({
    super.key,
    required this.icon,
    required this.title,
    this.text,
  });

  final IconData icon;
  final String title;
  final String? text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSheetIconTile(icon: icon, size: 48),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: context.todoScheme.onSurface,
          ),
        ),
        if (text != null) ...[
          const SizedBox(height: 4),
          TodoHint(text!, center: true),
        ],
      ],
    ),
  );
}

class TodoAvatar extends StatelessWidget {
  const TodoAvatar({super.key, required this.person, this.size = 34});

  final TodoPerson person;
  final double size;

  static const _colors = [
    Color(0xFF4F46E5),
    Color(0xFF0E7490),
    Color(0xFF15803D),
    Color(0xFFB45309),
    Color(0xFFBE185D),
    Color(0xFF7C3AED),
  ];

  @override
  Widget build(BuildContext context) => Tooltip(
    message: person.label,
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _colors[person.id.abs() % _colors.length],
      ),
      child: Text(
        size < 28 ? todoInitial(person.label) : todoInitials(person.label),
        style: TextStyle(
          fontSize: size * 0.38,
          height: 1,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    ),
  );
}

class TodoPersonTile extends StatelessWidget {
  const TodoPersonTile({
    super.key,
    required this.person,
    this.trailing,
    this.onTap,
    this.subtitle,
  });

  final TodoPerson person;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final details =
        subtitle ??
        (person.position.trim().isEmpty ? person.email : person.position);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        child: Row(
          children: [
            TodoAvatar(person: person),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (details.isNotEmpty && details != person.label)
                    Text(
                      details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    );
  }
}

class TodoPeoplePicker extends StatefulWidget {
  const TodoPeoplePicker({
    super.key,
    required this.selected,
    required this.onToggle,
    this.exclude = const {},
    this.hint = 'Поиск по имени, email…',
    this.empty = 'Никого не найдено',
    this.height = 220,
  });

  final Set<int> selected;
  final ValueChanged<int> onToggle;
  final Set<int> exclude;
  final String hint;
  final String empty;
  final double height;

  @override
  State<TodoPeoplePicker> createState() => _TodoPeoplePickerState();
}

class _TodoPeoplePickerState extends State<TodoPeoplePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final state = context.watch<TodoCubit>().state;
    final people = filterTodoPeople(
      state.people.values.toList(),
      _query,
      exclude: widget.exclude,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: todoField(
            context,
            widget.hint,
            icon: Icons.search_rounded,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: widget.height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: people.isEmpty
              ? Center(
                  child: state.peopleLoading
                      ? const TodoHint('Загрузка списка…')
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TodoHint(widget.empty),
                            if (state.people.isEmpty)
                              TextButton(
                                onPressed: context.todo.loadPeople,
                                child: const Text('Повторить'),
                              ),
                          ],
                        ),
                )
              : Material(
                  type: MaterialType.transparency,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(6),
                    itemCount: people.length,
                    itemBuilder: (context, i) {
                      final on = widget.selected.contains(people[i].id);
                      return TodoPersonTile(
                        person: people[i],
                        onTap: () => widget.onToggle(people[i].id),
                        trailing: AppIcon(
                          on
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          color: on ? scheme.primary : scheme.outline,
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class TodoMediaImage extends StatefulWidget {
  const TodoMediaImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.placeholder = const SizedBox.expand(),
    this.cacheWidth,
  });

  final String path;
  final BoxFit fit;
  final Widget placeholder;
  final int? cacheWidth;

  @override
  State<TodoMediaImage> createState() => _TodoMediaImageState();
}

class _TodoMediaImageState extends State<TodoMediaImage> {
  late var _bytes = context.todo.media(widget.path);

  @override
  void didUpdateWidget(TodoMediaImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _bytes = context.todo.media(widget.path);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _bytes,
    builder: (context, snap) => snap.hasData
        ? Image.memory(
            snap.data!,
            fit: widget.fit,
            gaplessPlayback: true,
            cacheWidth: widget.cacheWidth,
            errorBuilder: (_, _, _) => widget.placeholder,
          )
        : widget.placeholder,
  );
}
