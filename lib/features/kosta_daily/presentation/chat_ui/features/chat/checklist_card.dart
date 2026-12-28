import 'package:flutter/material.dart';

import '../../../../../../core/widgets/app_icon.dart';
import '../../../../domain/entities/chat_entities.dart';
import 'poll_card.dart';

class ChecklistCard extends StatefulWidget {
  const ChecklistCard({
    super.key,
    required this.checklist,
    required this.fg,
    required this.meta,
    required this.accent,
    required this.onToggle,
    required this.onAdd,
    required this.onRemove,
    this.textScale = 1,
  });

  final ChatChecklist checklist;
  final Color fg;
  final Color meta;
  final Color accent;
  final double textScale;
  final ValueChanged<int> onToggle;
  final Future<String?> Function(String text) onAdd;
  final ValueChanged<int> onRemove;

  @override
  State<ChecklistCard> createState() => _ChecklistCardState();
}

class _ChecklistCardState extends State<ChecklistCard> {
  final _draft = TextEditingController();
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _draft.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _draft.text.trim();
    if (text.isEmpty || _adding || widget.checklist.isFull) return;
    setState(() => _adding = true);
    final problem = await widget.onAdd(text);
    if (!mounted) return;
    if (problem == null) _draft.clear();
    setState(() => _adding = false);
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.checklist;
    final fg = widget.fg;
    final total = list.tasks.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BoardHeading(
          label: 'Чеклист',
          status: '${list.doneCount}/$total',
          accent: widget.accent,
          meta: widget.meta,
        ),
        const SizedBox(height: 4),
        Text(
          list.title,
          style: TextStyle(
            color: fg,
            fontSize: 16 * widget.textScale,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        for (final task in list.tasks)
          _TaskRow(
            key: ValueKey(task.id),
            task: task,
            fg: fg,
            meta: widget.meta,
            accent: widget.accent,
            onToggle: list.canToggle ? () => widget.onToggle(task.id) : null,
            onRemove: list.canRemove && total > 1
                ? () => widget.onRemove(task.id)
                : null,
          ),
        if (list.canAppend && !list.isFull)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _draft,
                  enabled: !_adding,
                  maxLength: ChatChecklist.maxTaskLength,
                  style: TextStyle(color: fg, fontSize: 15),
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _add(),
                  decoration: InputDecoration(
                    hintText: 'Добавить задачу',
                    hintStyle: TextStyle(color: widget.meta, fontSize: 15),
                    counterText: '',
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Добавить задачу',
                visualDensity: VisualDensity.compact,
                icon: const AppIcon(Icons.add_rounded, size: 20),
                color: widget.accent,
                onPressed: _adding || _draft.text.trim().isEmpty ? null : _add,
              ),
            ],
          ),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    super.key,
    required this.task,
    required this.fg,
    required this.meta,
    required this.accent,
    required this.onToggle,
    required this.onRemove,
  });

  final ChatTask task;
  final Color fg;
  final Color meta;
  final Color accent;
  final VoidCallback? onToggle;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final done = task.isDone;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            checked: done,
            enabled: onToggle != null,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      AppIcon(
                        done
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 21,
                        color: done
                            ? accent
                            : onToggle == null
                            ? meta.withValues(alpha: 0.5)
                            : meta,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          task.text,
                          style: TextStyle(
                            color: done ? meta : fg,
                            fontSize: 15,
                            decoration: done
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (onRemove != null)
          IconButton(
            tooltip: 'Удалить задачу',
            visualDensity: VisualDensity.compact,
            icon: const AppIcon(Icons.close, size: 16),
            color: meta,
            onPressed: onRemove,
          ),
      ],
    );
  }
}
