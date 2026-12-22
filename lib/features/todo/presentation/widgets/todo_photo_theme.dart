import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/todo_photo_theme.dart';
import '../bloc/todo_cubit.dart';
import '../todo_ui.dart';

ThemeData todoPhotoThemeData(TodoPhotoPalette palette) => AppTheme.tinted(
  brightness: palette.dark ? Brightness.dark : Brightness.light,
  accent: Color(palette.accent),
  onAccent: Color(palette.onAccent),
  text: Color(palette.text),
  muted: Color(palette.muted),
  surface: Color(palette.surface),
  surfaceLow: Color(palette.column),
  surfaceHigh: Color(palette.raised),
  border: Color(palette.border),
  outline: Color(palette.outline),
);

class TodoPhotoTheme extends StatefulWidget {
  const TodoPhotoTheme({super.key, required this.child});

  final Widget child;

  @override
  State<TodoPhotoTheme> createState() => _TodoPhotoThemeState();
}

class _TodoPhotoThemeState extends State<TodoPhotoTheme> {
  ThemeData? _theme;
  String? _path;

  @override
  void initState() {
    super.initState();
    _path = context.todo.state.board?.backgroundPath;
    if (_path case final path?) _load(path);
  }

  void _changed(String? path) {
    _path = path;
    if (path == null) {
      setState(() => _theme = null);
    } else {
      _load(path);
    }
  }

  Future<void> _load(String path) async {
    ThemeData? theme;
    try {
      final bytes = await context.todo.media(path);
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: todoPhotoSampleSize,
        targetHeight: todoPhotoSampleSize,
      );
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      final pixels = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      theme = todoPhotoThemeData(
        deriveTodoPhotoPalette(pixels!.buffer.asUint8List()),
      );
    } catch (_) {}
    if (mounted && _path == path) setState(() => _theme = theme);
  }

  @override
  Widget build(BuildContext context) => BlocListener<TodoCubit, TodoState>(
    listenWhen: (_, next) => next.board?.backgroundPath != _path,
    listener: (_, state) => _changed(state.board?.backgroundPath),
    child: Theme(data: _theme ?? Theme.of(context), child: widget.child),
  );
}
