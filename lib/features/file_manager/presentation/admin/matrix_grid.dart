import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';

class MatrixCell {
  const MatrixCell({
    required this.icon,
    required this.color,
    required this.label,
    this.ruled = false,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final bool ruled;
  final VoidCallback? onTap;
}

class MatrixGrid extends StatefulWidget {
  const MatrixGrid({
    super.key,
    required this.corner,
    required this.columns,
    required this.rows,
    required this.head,
    required this.cell,
    required this.onRefresh,
  });

  final Widget corner;
  final List<String> columns;
  final int rows;
  final Widget Function(int row) head;
  final MatrixCell Function(int row, int column) cell;
  final Future<void> Function() onRefresh;

  @override
  State<MatrixGrid> createState() => _MatrixGridState();
}

class _MatrixGridState extends State<MatrixGrid> {
  final _across = ScrollController();

  @override
  void dispose() {
    _across.dispose();
    super.dispose();
  }

  Widget _row({
    required Color surface,
    required Color line,
    required double head,
    required double height,
    required Widget title,
    required List<Widget> cells,
  }) => SizedBox(
    height: height,
    child: Stack(
      children: [
        Padding(
          padding: EdgeInsets.only(left: head),
          child: Row(children: cells),
        ),
        AnimatedBuilder(
          animation: _across,
          builder: (_, child) => Transform.translate(
            offset: Offset(
              _across.hasClients ? _across.offset.clamp(0, double.infinity) : 0,
              0,
            ),
            child: child,
          ),
          child: Container(
            width: head,
            height: height,
            padding: const EdgeInsets.only(left: 16, right: 8),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: surface,
              border: Border(
                right: BorderSide(color: line),
                bottom: BorderSide(color: line),
              ),
            ),
            child: title,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scheme = Theme.of(context).colorScheme;
      final scale = (MediaQuery.textScalerOf(context).scale(100) / 100).clamp(
        1.0,
        1.6,
      );
      final head = (constraints.maxWidth * 0.42).clamp(140.0, 280.0);
      final wide = 68.0 * scale;
      final height = 52.0 * scale;
      final surface = Theme.of(context).scaffoldBackgroundColor;
      final line = scheme.outlineVariant.withValues(alpha: 0.6);
      final width = head + wide * widget.columns.length;
      return SingleChildScrollView(
        controller: _across,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: width < constraints.maxWidth ? constraints.maxWidth : width,
          child: Column(
            children: [
              _row(
                surface: surface,
                line: line,
                head: head,
                height: 60 * scale,
                title: widget.corner,
                cells: [
                  for (final column in widget.columns)
                    SizedBox(
                      width: wide,
                      child: Tooltip(
                        message: column,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Text(
                            column,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              Expanded(
                child: RefreshIndicator.adaptive(
                  onRefresh: widget.onRefresh,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.paddingOf(context).bottom + 24,
                    ),
                    itemCount: widget.rows,
                    itemBuilder: (context, row) => _row(
                      surface: surface,
                      line: line,
                      head: head,
                      height: height,
                      title: widget.head(row),
                      cells: [
                        for (var i = 0; i < widget.columns.length; i++)
                          SizedBox(
                            width: wide,
                            child: Center(child: _Cell(widget.cell(row, i))),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Cell extends StatelessWidget {
  const _Cell(this.cell);

  final MatrixCell cell;

  @override
  Widget build(BuildContext context) {
    final ink = context.readableInk(cell.color);
    return Semantics(
      container: true,
      button: cell.onTap != null,
      label: cell.label,
      excludeSemantics: true,
      child: Material(
        color: cell.color.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: cell.ruled ? BorderSide(color: ink, width: 2) : BorderSide.none,
        ),
        child: InkWell(
          key: ValueKey('cell-${cell.label}'),
          borderRadius: BorderRadius.circular(10),
          onTap: cell.onTap,
          child: SizedBox.square(
            dimension: 40,
            child: AppIcon(cell.icon, size: 18, color: ink),
          ),
        ),
      ),
    );
  }
}
