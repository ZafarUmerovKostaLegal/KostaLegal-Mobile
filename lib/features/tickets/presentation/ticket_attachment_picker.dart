import 'package:file_picker/file_picker.dart';

typedef TicketAttachment = ({String path, String name});
typedef TicketAttachmentPicker = Future<TicketAttachment?> Function();

Future<TicketAttachment?> pickTicketAttachment() async {
  final file = await FilePicker.pickFile();
  final path = file?.path;
  return file == null || path == null || path.isEmpty
      ? null
      : (path: path, name: file.name);
}
