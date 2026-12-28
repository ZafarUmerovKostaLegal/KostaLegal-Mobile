import 'dart:typed_data';
import 'file_models.dart';

typedef PickedFile = ({String path, String name, int size});

typedef FileBytes = ({String name, Uint8List bytes});

abstract class DiskRepository {
  Future<DiskView> browse(String? folderId, {bool hidden = false});
  Future<DiskSearch> search(
    String query, {
    String? folderId,
    bool hidden = false,
  });
  Future<List<FolderNode>> tree({bool hidden = false});
  Future<void> createFolder(String name, String? parentId);
  Future<void> rename(DiskItem item, String name);
  Future<void> hide(List<DiskItem> items, {required bool hidden});
  Future<void> transfer(
    List<DiskItem> items,
    String? targetId, {
    required bool copy,
  });
  Future<void> remove(List<DiskItem> items);
  Future<ZipLink> zip(List<DiskItem> items, String name);
  Future<List<DiskGrant>> grants(String? folderId);
  Future<void> grant(String? folderId, DiskGrant grant);
  Future<void> revoke(String? folderId, int userId);
  Future<List<DeletedFile>> deleted();
  Future<void> restore(String id);
  Future<List<FilePerson>> colleagues();
}

abstract class MattersRepository {
  Future<FilesDirectory> directory();
  Future<MatterView> browse(String matterId, String? folderId);
  Future<void> createFolder(String matterId, String name, String? parentId);
  Future<void> renameFolder(String id, String name);
  Future<void> moveFolder(String id, String? parentId);
  Future<void> deleteFolder(String id);
  Future<DocDetail> document(String id);
  Future<void> updateDocument(
    String id, {
    String? name,
    String? docType,
    String? description,
  });
  Future<void> moveDocument(String id, String? folderId);
  Future<void> checkout(String id);
  Future<void> discardCheckout(String id);
  Future<void> checkin(String id, {PickedFile? file, String comment = ''});
  Future<void> restoreVersion(String id, int version);
  Future<void> deleteDocument(String id);
  Future<List<MatterDoc>> recent();
  Future<DocSearch> search(String query, {FileKind? kind});
  Future<FilesFavorites> favorites();
  Future<void> favorite(
    FavoriteKind kind,
    String id, {
    required String matterId,
    required bool on,
  });
  Future<List<TrashItem>> trash({bool archived = false});
  Future<void> restoreTrash(TrashItem item);
  Future<void> purgeTrash(TrashItem item);
  Future<List<AccessRequest>> requests({bool all = false});
  Future<void> requestAccess(String matterId, FileLevel level, String reason);
  Future<void> decide(String requestId, {FileLevel? level});
}

enum FavoriteKind { client, matter, folder, document }

abstract class FileContents {
  Future<FileBytes> content(FileRef file, {bool inline = false});
  Future<Uri> link(FileRef file);
  Future<ArchiveView> archive(FileRef file);
  Future<FileBytes> entry(FileRef file, ArchiveEntry entry);
  Future<MailView> mail(FileRef file);
  Future<FileBytes> attachment(FileRef file, MailAttachment attachment);
}

abstract class FileUploads {
  Future<UploadResult> upload(
    UploadTarget target,
    PickedFile file,
    UploadSession session, {
    bool allowDuplicate = false,
    void Function(int sent)? onProgress,
  });

  Future<void> discard(UploadTarget target, UploadSession session);
}
