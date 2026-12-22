import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

class ExportPhoto {
  const ExportPhoto({
    required this.jpeg,
    required this.width,
    required this.height,
  });

  final Uint8List jpeg;
  final int width;
  final int height;
}

Future<ExportPhoto?> prepareExportPhoto(
  Uint8List source, {
  int maxSide = 1280,
}) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(source);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        final scale = min(1.0, maxSide / max(width, height));
        return ui.TargetImageSize(
          width: max(1, (width * scale).round()),
          height: max(1, (height * scale).round()),
        );
      },
    );
    final frame = (await codec.getNextFrame()).image;
    final width = frame.width;
    final height = frame.height;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
      ..drawImage(frame, ui.Offset.zero, ui.Paint());
    final flat = await recorder.endRecording().toImage(width, height);
    final pixels = (await flat.toByteData())!.buffer.asUint8List();
    frame.dispose();
    flat.dispose();
    codec.dispose();
    final jpeg = await Isolate.run(
      () => img.encodeJpg(
        img.Image.fromBytes(
          width: width,
          height: height,
          bytes: pixels.buffer,
          numChannels: 4,
        ),
        quality: 85,
      ),
    );
    return ExportPhoto(jpeg: jpeg, width: width, height: height);
  } catch (_) {
    return null;
  }
}
