import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../domain/equipment_qr.dart';

typedef InventoryScan = Future<String?> Function(BuildContext context);

Future<String?> openInventoryScanner(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const InventoryScanPage(),
      ),
    );

class InventoryScanPage extends StatefulWidget {
  const InventoryScanPage({super.key});

  @override
  State<InventoryScanPage> createState() => _InventoryScanPageState();
}

class _InventoryScanPageState extends State<InventoryScanPage> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _done = false;
  bool _foreign = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done || capture.barcodes.isEmpty) return;
    final code = capture.barcodes
        .map((b) => equipmentCodeFromScan(b.rawValue ?? ''))
        .nonNulls
        .firstOrNull;
    if (code == null) {
      if (!_foreign) setState(() => _foreign = true);
      return;
    }
    _done = true;
    HapticFeedback.mediumImpact();
    Navigator.pop(context, code);
  }

  String _problem(MobileScannerException error) => switch (error.errorCode) {
    MobileScannerErrorCode.permissionDenied =>
      'Нет доступа к камере. Разрешите его в настройках телефона.',
    MobileScannerErrorCode.unsupported =>
      'На этом устройстве сканер не работает.',
    _ => 'Не удалось включить камеру. Закройте сканер и попробуйте ещё раз.',
  };

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(48),
                child: Text(
                  _problem(error),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white, width: 3),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Закрыть',
                      color: Colors.white,
                      icon: const AppIcon(Icons.close_rounded),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _controller.toggleTorch,
                      tooltip: 'Фонарик',
                      color: Colors.white,
                      icon: const AppIcon(Icons.flashlight_on_rounded),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  margin: const EdgeInsets.all(24),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _foreign
                        ? 'Эта наклейка не из набора QR для техники'
                        : 'Наведите камеру на QR-наклейку техники',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
