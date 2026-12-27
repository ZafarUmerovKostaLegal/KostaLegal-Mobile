import '../../../core/network/api_client.dart';
import '../domain/file_models.dart';
import '../domain/file_repository.dart';
import 'disk_repository_impl.dart';
import 'file_parsers.dart';
import 'matters_repository_impl.dart';

const _download = Duration(minutes: 5);

class FileContentsImpl implements FileContents {
  FileContentsImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  String _path(FileRef file, [String part = '', bool inline = false]) {
    final base = file.matter
        ? '$mattersBase/documents/${fileSegment(file.id)}'
        : '$diskBase/files/${fileSegment(file.id)}';
    final query = [
      if (file.matter)
        if (file.version case final version?) 'version=$version',
      if (inline) 'inline=true',
    ].join('&');
    return '$base$part${query.isEmpty ? '' : '?$query'}';
  }

  Future<FileBytes> _bytes(String path, String name) async => (
    name: name.split('/').last,
    bytes: (await _api.getBinary(path, timeout: _download)).bodyBytes,
  );

  @override
  Future<FileBytes> content(FileRef file, {bool inline = false}) =>
      _bytes(_path(file, file.matter ? '/content' : '', inline), file.name);

  @override
  Future<Uri> link(FileRef file) async => fileLink(
    _api,
    fileMap(fileJson(await _api.post(_path(file, '/link'))))['url'],
  );

  @override
  Future<ArchiveView> archive(FileRef file) async => parseArchive(
    fileJson(await _api.get(_path(file, '/archive'), timeout: fileSlow)),
  );

  @override
  Future<FileBytes> entry(FileRef file, ArchiveEntry entry) =>
      _bytes(_path(file, '/archive/${entry.index}', true), entry.path);

  @override
  Future<MailView> mail(FileRef file) async => parseMail(
    fileJson(await _api.get(_path(file, '/email'), timeout: fileSlow)),
  );

  @override
  Future<FileBytes> attachment(FileRef file, MailAttachment attachment) =>
      _bytes(_path(file, '/email/${attachment.index}', true), attachment.name);
}
