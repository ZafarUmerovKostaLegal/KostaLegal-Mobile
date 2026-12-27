import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/hr_logic.dart';
import '../bloc/hr_card_cubit.dart';
import '../hr_ui.dart';
import '../pages/photo_crop_page.dart';

Future<void> cropHrPhoto(
  BuildContext context,
  Future<Uint8List> Function() bytes,
) async {
  final cubit = context.read<HrCardCubit>();
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => PhotoCropPage(bytes: bytes, onSave: cubit.uploadPhoto),
    ),
  );
  if (saved == true && context.mounted) {
    context.showAppMessage('Фото сохранено');
  }
}

Future<void> pickHrPhoto(BuildContext context, HrEnv env) async {
  final picked = await pickLocalFiles(
    context,
    env.device,
    problem: photoProblem,
    title: 'Главное фото',
    extensions: photoExtensions,
  );
  if (!context.mounted) return;
  if (picked.error case final error?) return context.showAppMessage(error);
  if (picked.files.firstOrNull case final file?) {
    await cropHrPhoto(context, () => env.readFile(file.path));
  }
}
