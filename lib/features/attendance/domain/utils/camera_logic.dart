import '../../../../core/auth/org_roles.dart';
import '../entities/camera_data.dart';
import 'attendance_logic.dart';

const cameraCsvLimit = 40 * 1024 * 1024;

enum CameraTone { idle, ok, warning, error }

bool canManageCameraData(String? role, [String? position]) =>
    canAccessAdminPanel(role, position) ||
    normalizeOrgRoleKey(role) == 'it отдел';

String groupedNumber(int value) =>
    '$value'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '\u00A0');

String cameraStoredText(CameraStatus status) => status.total == 0
    ? 'В базе пока нет отметок'
    : 'В базе ${groupedNumber(status.total)} '
          '${plural(status.total, 'отметка', 'отметки', 'отметок')} · '
          '${formatShortDate(status.from)} — ${formatShortDate(status.to)}';

(CameraTone, String) cameraPollText(CameraStatus status) {
  final error = status.pollError;
  if (error != null) {
    final short = error.length > 120 ? '${error.substring(0, 120)}…' : error;
    return (CameraTone.error, 'Ошибка опроса камер: $short');
  }
  if (!status.polling) {
    return (CameraTone.warning, 'Автообновление с камер выключено');
  }
  return status.lastPoll == null
      ? (CameraTone.idle, 'Камеры ещё не опрашивались')
      : (
          CameraTone.ok,
          'Камеры опрошены в ${formatAttendanceTime(status.lastPoll)}',
        );
}

String cameraReloadText(CameraStatus status) {
  if (status.loadError case final error?) {
    return 'Загрузка с камер не удалась: $error';
  }
  final silent = status.silentCameras;
  return 'Отметки с камер загружены: ${groupedNumber(status.loaded)}'
      '${silent == 0 ? '' : '. Ошибок от камер: $silent'}';
}

String? cameraCsvProblem(String name, int size) {
  if (!name.toLowerCase().endsWith('.csv')) return 'Нужен файл .csv';
  if (size == 0) return 'Файл пустой — проверьте, что экспорт завершился';
  return size > cameraCsvLimit ? 'Файл больше 40 МБ' : null;
}

String cameraImportText(CameraImport result) {
  final names = result.unmapped;
  final rest = names.length > 8 ? ' и ещё ${names.length - 8}' : '';
  final missed = names.isEmpty
      ? ''
      : '. Не сопоставлены: ${names.take(8).join(', ')}$rest';
  if (result.mapped == 0) {
    return names.isEmpty
        ? 'В файле нет строк с отметками — проверьте, что экспорт завершился'
        : 'Ни одна отметка не загружена$missed';
  }
  final count = result.stored > 0 ? result.stored : result.mapped;
  return 'Импортировано ${groupedNumber(count)} '
      '${plural(count, 'отметка', 'отметки', 'отметок')} за '
      '${formatShortDate(result.from)} — ${formatShortDate(result.to)}$missed';
}
