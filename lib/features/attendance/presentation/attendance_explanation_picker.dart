import 'package:file_picker/file_picker.dart';

typedef AttendanceExplanation = ({String path, String name});
typedef AttendanceExplanationPicker = Future<AttendanceExplanation?> Function();

Future<AttendanceExplanation?> pickAttendanceExplanation() async {
  final file = await FilePicker.pickFile(type: FileType.image);
  final path = file?.path;
  return file == null || path == null || path.isEmpty
      ? null
      : (path: path, name: file.name);
}
