import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/file_manager/domain/file_logic.dart';
import 'package:kosta_legal/features/file_manager/domain/file_models.dart';

import 'file_test_support.dart';

void main() {
  test('sizes are readable', () {
    expect(fileSizeLabel(0), '0 Б');
    expect(fileSizeLabel(900), '900 Б');
    expect(fileSizeLabel(1536), '1,5 КБ');
    expect(fileSizeLabel(1024 * 1024), '1 МБ');
    expect(fileSizeLabel(250 * 1024 * 1024), '250 МБ');
  });

  test('the preview depends on the type and the size', () {
    expect(filePreviewOf('A.PDF', 10), FilePreview.bytes);
    expect(filePreviewOf('a.pdf', fileMemoryLimit + 1), FilePreview.none);
    expect(filePreviewOf('a.docx', 10), FilePreview.office);
    expect(filePreviewOf('a.doc', 10), FilePreview.none);
    expect(filePreviewOf('a.csv', 10), FilePreview.text);
    expect(filePreviewOf('a.txt', fileTextLimit + 1), FilePreview.none);
    expect(filePreviewOf('a.zip', fileMemoryLimit * 9), FilePreview.archive);
    expect(filePreviewOf('a.rar', 10), FilePreview.none);
    expect(filePreviewOf('a.eml', 10), FilePreview.mail);
    expect(filePreviewOf('a.msg', 10), FilePreview.none);
    expect(filePreviewOf('без расширения', 10), FilePreview.none);
  });

  test('names are checked like on the server', () {
    expect(diskNameProblem('Договор 1'), isNull);
    expect(diskNameProblem('  '), isNotNull);
    expect(diskNameProblem('а/б'), isNotNull);
    expect(diskNameProblem('а/б', path: true), isNull);
    expect(diskNameProblem('а:б', path: true), isNotNull);
    expect(diskNameProblem('//', path: true), isNotNull);
    expect(diskNameProblem('а' * 301), isNotNull);
  });

  test('uploads refuse empty and huge files', () {
    expect(uploadProblem(0), isNotNull);
    expect(uploadProblem(1), isNull);
    expect(uploadProblem(fileUploadLimit), isNull);
    expect(uploadProblem(fileUploadLimit + 1), isNotNull);
  });

  test('numbers in names are compared as numbers', () {
    final names = ['Акт 10', 'акт 2', 'Акт 1', 'Акт']..sort(compareFileNames);
    expect(names, ['Акт', 'Акт 1', 'акт 2', 'Акт 10']);
  });

  test('folders stay above files in any order', () {
    final items = [
      const DiskItem(id: 'a', name: 'б.txt', size: 5),
      DiskItem(id: 'b', name: 'а.txt', size: 9, updatedAt: DateTime(2026)),
      const DiskItem(id: 'c', name: 'я', folder: true),
    ];
    String ids(FileSort sort, {bool descending = false}) => sortDisk(
      items,
      sort,
      descending: descending,
    ).map((item) => item.id).join();
    expect(ids(FileSort.name), 'cba');
    expect(ids(FileSort.name, descending: true), 'cab');
    expect(ids(FileSort.size), 'cab');
    expect(ids(FileSort.date, descending: true), 'cba');
  });

  test('folder places skip the moved branch', () {
    const folders = [
      FolderNode(id: 'b', name: '2026', parentId: 'a'),
      FolderNode(id: 'a', name: 'Договоры'),
      FolderNode(id: 'c', name: 'Архив'),
      FolderNode(id: 'x', name: 'Петля', parentId: 'x'),
    ];
    expect(folderPlaces(folders, root: 'Диск').map((place) => place.label), [
      'Диск',
      'Архив',
      'Договоры',
      'Договоры / 2026',
      'Петля',
    ]);
    expect(
      folderPlaces(
        folders,
        root: 'Диск',
        without: {'a'},
      ).map((place) => place.id),
      [null, 'c', 'x'],
    );
  });

  test('folders with a hidden parent are shown in the root', () {
    const folders = [
      FolderNode(id: 'a', name: 'А'),
      FolderNode(id: 'b', name: 'Б', parentId: 'a'),
      FolderNode(id: 'c', name: 'В', parentId: 'closed'),
    ];
    expect(foldersIn(folders, null).map((folder) => folder.id), ['a', 'c']);
    expect(foldersIn(folders, 'a').map((folder) => folder.id), ['b']);
  });

  group('document rights', () {
    DocRights rights(
      MatterDoc doc, {
      FileLevel level = FileLevel.edit,
      bool manager = false,
    }) => docRights(
      DocDetail(doc: doc, level: level),
      userId: 7,
      manager: manager,
    );

    test('readers only look', () {
      final read = rights(testDoc('1'), level: FileLevel.read);
      expect((read.edit, read.save, read.checkout), (false, false, false));
    });

    test('editors change but do not download', () {
      final edit = rights(testDoc('1'));
      expect((edit.edit, edit.save, edit.checkout), (true, false, true));
      expect(rights(testDoc('1', readOnly: true)).edit, isFalse);
    });

    test('managers download', () {
      expect(rights(testDoc('1'), level: FileLevel.manage).save, isTrue);
    });

    test('a document taken by a colleague is closed', () {
      final doc = testDoc('1', lockedById: 8);
      final other = rights(doc);
      expect(
        (other.edit, other.checkout, other.release),
        (false, false, false),
      );
      expect(other.lockedByOther, isTrue);
      final manager = rights(doc, manager: true);
      expect((manager.edit, manager.release), (true, true));
    });

    test('own document can be returned', () {
      final own = rights(testDoc('1', lockedById: 7));
      expect((own.edit, own.release, own.checkout), (true, true, false));
    });

    test('letters are not taken for editing', () {
      expect(rights(testDoc('1', kind: FileKind.email)).checkout, isFalse);
    });
  });

  test('matters are filtered by owner, access and text', () {
    const directory = FilesDirectory(
      clients: [
        FilesClient(
          id: 'z',
          name: 'Ёлка',
          matters: [
            FilesMatter(id: '1', name: 'Старое', closed: true, mine: true),
            FilesMatter(id: '2', name: 'Спор', code: 'E-5'),
            FilesMatter(id: '3', name: 'Чужое', level: FileLevel.none),
          ],
        ),
        FilesClient(
          id: 'a',
          name: 'Архивный',
          archived: true,
          matters: [FilesMatter(id: '4', name: 'Дело')],
        ),
        FilesClient(id: 'n', name: 'Пустой'),
      ],
    );
    List<String> ids({bool mine = false, String query = ''}) => [
      for (final client in visibleClients(directory, mine: mine, query: query))
        for (final matter in client.matters) matter.id,
    ];
    expect(ids(), ['2', '1', '4']);
    expect(ids(mine: true), ['1']);
    expect(ids(query: 'елка e-5'), ['2']);
    expect(ids(query: 'нет'), isEmpty);
  });
}
