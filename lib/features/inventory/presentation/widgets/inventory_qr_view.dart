import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../domain/equipment_qr.dart';
import '../../domain/inventory_models.dart';
import '../inventory_files.dart';
import '../inventory_ui.dart';
import '../pages/inventory_scan_page.dart';

const _ink = Color(0xFF0F172A);

class InventoryQrView extends StatefulWidget {
  const InventoryQrView({
    super.key,
    required this.files,
    required this.onOpenTag,
    this.scan = openInventoryScanner,
  });

  final InventoryFiles files;
  final ValueChanged<String> onOpenTag;
  final InventoryScan scan;

  @override
  State<InventoryQrView> createState() => _InventoryQrViewState();
}

class _InventoryQrViewState extends State<InventoryQrView> {
  final _codes = equipmentQrCodes();
  InventoryDocument? _document;
  String? _busy;

  Future<void> _scan() async {
    final code = await widget.scan(context);
    if (code != null && mounted) widget.onOpenTag(code);
  }

  Future<void> _deliver(
    String action,
    Future<String?> Function(InventoryDocument document) deliver,
  ) async {
    if (_busy != null) return;
    setState(() => _busy = action);
    String? message;
    try {
      if (_document == null) {
        final result = await context.inventory.qrStickers();
        _document = result.value;
        message = result.error;
      }
      final document = _document;
      if (document != null) message = await deliver(document);
    } catch (_) {
      message = 'Не удалось собрать коды';
    }
    if (!mounted) return;
    setState(() => _busy = null);
    if (message != null) context.showAppMessage(message);
  }

  void _print() => _deliver('print', (document) async {
    await widget.files.printDocument(document);
    return null;
  });

  void _save() => _deliver(
    'save',
    (document) async =>
        await widget.files.save(document) ? 'Наклейки сохранены' : null,
  );

  @override
  Widget build(BuildContext context) => ResponsivePageBody(
    edgeToEdge: true,
    child: Builder(
      builder: (context) => Column(
        children: [
          PageGutter(child: _toolbar()),
          const SizedBox(height: 10),
          Expanded(child: _grid(context)),
        ],
      ),
    ),
  );

  Widget _toolbar() => Row(
    children: [
      Expanded(
        child: SizedBox(
          height: 44,
          child: FilledButton.icon(
            onPressed: _scan,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const AppIcon(Icons.qr_code_scanner_rounded, size: 20),
            label: const Text('Сканировать'),
          ),
        ),
      ),
      const SizedBox(width: 8),
      AppToolButton(
        icon: Icons.print_outlined,
        tooltip: 'Печать',
        busy: _busy == 'print',
        onPressed: _print,
      ),
      const SizedBox(width: 8),
      AppToolButton(
        icon: Icons.download_rounded,
        tooltip: 'Скачать PDF',
        busy: _busy == 'save',
        onPressed: _save,
      ),
    ],
  );

  Widget _grid(BuildContext context) {
    final gutter = PageInsets.gutterOf(context);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
          sliver: const SliverToBoxAdapter(
            child: AppHint(
              '24 наклейки 4×4 см на лист A4. При печати: масштаб 100%, '
              'поля «Нет». Нажмите на код, чтобы открыть карточку техники.',
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 130,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.88,
            ),
            itemCount: _codes.length,
            itemBuilder: (context, index) => _Sticker(
              code: _codes[index],
              onTap: () => widget.onOpenTag(_codes[index]),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom),
        ),
      ],
    );
  }
}

class _Sticker extends StatelessWidget {
  const _Sticker({required this.code, required this.onTap});

  final String code;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: context.invScheme.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
        child: Column(
          children: [
            Expanded(child: InventoryQrCode(code: code)),
            const SizedBox(height: 6),
            Text(
              code,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _ink,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class InventoryQrCode extends StatefulWidget {
  const InventoryQrCode({super.key, required this.code});

  final String code;

  @override
  State<InventoryQrCode> createState() => _InventoryQrCodeState();
}

class _InventoryQrCodeState extends State<InventoryQrCode> {
  late QrImage _image = _build();

  QrImage _build() => QrImage(
    QrCode.fromData(
      data: equipmentQrUrl(widget.code),
      errorCorrectLevel: QrErrorCorrectLevel.M,
    ),
  );

  @override
  void didUpdateWidget(InventoryQrCode old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code) _image = _build();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _QrPainter(_image),
        child: const SizedBox.expand(),
      ),
    ),
  );
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.image);

  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    final count = image.moduleCount;
    final step = size.shortestSide / count;
    final path = Path();
    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        if (image.isDark(row, col)) {
          path.addRect(Rect.fromLTWH(col * step, row * step, step, step));
        }
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = _ink
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.image != image;
}
