import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

const photoAspect = 1.15;
const maxPhotoZoom = 3.0;
const _outWidth = 1150;
const _outHeight = 1000;
const _decodeSide = 3000;

class PhotoCrop {
  const PhotoCrop({
    required this.image,
    required this.frame,
    this.zoom = 1,
    this.offset = ui.Offset.zero,
  });

  final ui.Size image;
  final ui.Size frame;
  final double zoom;
  final ui.Offset offset;

  double get scale =>
      math.max(frame.width / image.width, frame.height / image.height) * zoom;

  ui.Rect get placed {
    final size = image * scale;
    return ui.Rect.fromLTWH(
      (frame.width - size.width) / 2 + offset.dx,
      (frame.height - size.height) / 2 + offset.dy,
      size.width,
      size.height,
    );
  }

  ui.Rect get source => ui.Rect.fromLTWH(
    -placed.left / scale,
    -placed.top / scale,
    frame.width / scale,
    frame.height / scale,
  ).intersect(ui.Offset.zero & image);

  PhotoCrop change({double? zoom, ui.Offset? offset, ui.Size? frame}) {
    final next = PhotoCrop(
      image: image,
      frame: frame ?? this.frame,
      zoom: (zoom ?? this.zoom).clamp(1, maxPhotoZoom),
      offset: offset ?? this.offset,
    );
    final size = image * next.scale;
    final x = math.max(0.0, (size.width - next.frame.width) / 2);
    final y = math.max(0.0, (size.height - next.frame.height) / 2);
    return PhotoCrop(
      image: image,
      frame: next.frame,
      zoom: next.zoom,
      offset: ui.Offset(
        next.offset.dx.clamp(-x, x),
        next.offset.dy.clamp(-y, y),
      ),
    );
  }
}

Future<ui.Image> decodePhoto(Uint8List bytes) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) {
      final side = math.max(width, height);
      if (side <= _decodeSide) return const ui.TargetImageSize();
      return ui.TargetImageSize(
        width: math.max(1, width * _decodeSide ~/ side),
        height: math.max(1, height * _decodeSide ~/ side),
      );
    },
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

Uint8List _encode(Uint8List pixels) => img.encodeJpg(
  img.Image.fromBytes(
    width: _outWidth,
    height: _outHeight,
    bytes: pixels.buffer,
    bytesOffset: pixels.offsetInBytes,
    numChannels: 4,
  ),
  quality: 92,
);

Future<Uint8List> cropPhoto(ui.Image image, ui.Rect source) async {
  const target = ui.Rect.fromLTWH(0, 0, _outWidth + 0.0, _outHeight + 0.0);
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder, target)
    ..drawRect(target, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
    ..drawImageRect(
      image,
      source,
      target,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final picture = recorder.endRecording();
  final result = await picture.toImage(_outWidth, _outHeight);
  picture.dispose();
  final data = await result.toByteData();
  result.dispose();
  return compute(_encode, data!.buffer.asUint8List());
}
