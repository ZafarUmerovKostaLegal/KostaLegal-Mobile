import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../photo_crop.dart';

class _EagerScale extends ScaleGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class PhotoCropPage extends StatefulWidget {
  const PhotoCropPage({super.key, required this.bytes, required this.onSave});

  final Future<Uint8List> Function() bytes;
  final Future<String?> Function(Uint8List jpeg) onSave;

  @override
  State<PhotoCropPage> createState() => _PhotoCropPageState();
}

class _PhotoCropPageState extends State<PhotoCropPage> {
  ui.Image? _image;
  PhotoCrop? _crop;
  double _startZoom = 1;
  bool _failed = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final image = await decodePhoto(await widget.bytes());
      if (!mounted) return image.dispose();
      setState(() => _image = image);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  PhotoCrop _cropFor(ui.Image image, Size frame) {
    final crop = _crop;
    if (crop != null && crop.frame == frame) return crop;
    return _crop =
        (crop ??
                PhotoCrop(
                  image: Size(image.width + 0.0, image.height + 0.0),
                  frame: frame,
                ))
            .change(frame: frame);
  }

  void _start(ScaleStartDetails details) => _startZoom = _crop?.zoom ?? 1;

  void _gesture(ScaleUpdateDetails details) {
    final crop = _crop;
    if (crop == null || _busy) return;
    setState(
      () => _crop = crop.change(
        zoom: _startZoom * details.scale,
        offset: crop.offset + details.focalPointDelta,
      ),
    );
  }

  Future<void> _save() async {
    final image = _image;
    final crop = _crop;
    if (image == null || crop == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      error = await widget.onSave(await cropPhoto(image, crop.source));
    } catch (_) {
      error = 'Не удалось подготовить фото';
    }
    if (!mounted) return;
    if (error == null) return Navigator.of(context).pop(true);
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Главное фото')),
        body: SafeArea(
          top: false,
          child: _failed
              ? const Center(
                  child: AppEmptyState(
                    icon: Icons.broken_image_outlined,
                    title: 'Не удалось открыть снимок',
                    text: 'Выберите другой файл: JPG, PNG или WEBP',
                  ),
                )
              : image == null
              ? const Center(child: AppSpinner())
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(16),
                      children: [
                        const AppHint(
                          'Подвиньте снимок и приблизьте, чтобы лицо было '
                          'в центре',
                        ),
                        const SizedBox(height: 12),
                        AspectRatio(
                          aspectRatio: photoAspect,
                          child: LayoutBuilder(
                            builder: (context, box) {
                              final crop = _cropFor(image, box.biggest);
                              return Semantics(
                                label: 'Область снимка',
                                child: RawGestureDetector(
                                  key: const ValueKey('crop-frame'),
                                  gestures: {
                                    _EagerScale:
                                        GestureRecognizerFactoryWithHandlers<
                                          _EagerScale
                                        >(
                                          _EagerScale.new,
                                          (scale) => scale
                                            ..onStart = _start
                                            ..onUpdate = _gesture,
                                        ),
                                  },
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: ColoredBox(
                                      color: Colors.black,
                                      child: Stack(
                                        children: [
                                          Positioned.fromRect(
                                            rect: crop.placed,
                                            child: RawImage(
                                              image: image,
                                              fit: BoxFit.fill,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const AppIcon(Icons.image_outlined, size: 18),
                            Expanded(
                              child: Slider.adaptive(
                                value: _crop?.zoom ?? 1,
                                min: 1,
                                max: maxPhotoZoom,
                                semanticFormatterCallback: (value) =>
                                    'Увеличение ${(value * 100).round()}%',
                                onChanged: _busy
                                    ? null
                                    : (zoom) => setState(
                                        () => _crop = _crop?.change(zoom: zoom),
                                      ),
                              ),
                            ),
                            const AppIcon(Icons.image_outlined, size: 26),
                          ],
                        ),
                        if (_error case final error?) ...[
                          const SizedBox(height: 4),
                          AppHint(error, error: true),
                        ],
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _busy ? null : _save,
                          style: appButtonStyle,
                          child: _busy
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: AppSpinner(strokeWidth: 2),
                                )
                              : const Text('Сохранить фото'),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
