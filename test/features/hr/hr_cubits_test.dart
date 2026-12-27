import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kosta_legal/features/hr/domain/hr_logic.dart';
import 'package:kosta_legal/features/hr/domain/hr_models.dart';
import 'package:kosta_legal/features/hr/presentation/bloc/hr_card_cubit.dart';
import 'package:kosta_legal/features/hr/presentation/bloc/hr_people_cubit.dart';
import 'package:kosta_legal/features/hr/presentation/hr_ui.dart';
import 'package:kosta_legal/features/hr/presentation/photo_crop.dart';

import 'hr_test_support.dart';

void main() {
  late FakeHr hr;
  late FakeExtensions contacts;
  late FakeEquipment equipment;

  setUp(() {
    hr = FakeHr();
    contacts = FakeExtensions();
    equipment = FakeEquipment();
  });

  group('people', () {
    HrPeopleCubit create() {
      final cubit = HrPeopleCubit(repository: hr, contacts: contacts);
      addTearDown(cubit.close);
      return cubit;
    }

    test('load, search, filter', () async {
      final cubit = create();
      await cubit.load();
      expect(cubit.state.loaded, isTrue);
      expect(cubit.state.visible.length, 3);
      expect(cubit.state.photos, {1: 'v1'});
      cubit.search('орлов');
      expect(cubit.state.visible.single.id, 1);
      cubit.apply(const HrFilter(position: 'Юрист'));
      expect(cubit.state.visible.single.id, 2);
    });

    test('photos and extensions may fail without hiding people', () async {
      hr.broken.add('versions');
      contacts.broken = true;
      final cubit = create();
      await cubit.load();
      expect(cubit.state.staff.length, 3);
      expect(cubit.state.error, isNull);
      expect(cubit.state.extensions, isNull);
    });

    test('a failed refresh keeps the list', () async {
      final cubit = create();
      await cubit.load();
      hr.broken.add('people');
      await cubit.load();
      expect(cubit.state.staff.length, 3);
      expect(cubit.state.error, 'Сбой: people');
      expect(cubit.state.loading, isFalse);
    });

    test('photo version is replaced and removed', () async {
      final cubit = create();
      await cubit.load();
      cubit
        ..setPhoto(1, 'v2')
        ..setPhoto(2, 'n');
      expect(cubit.state.photos, {1: 'v2', 2: 'n'});
      cubit.setPhoto(1, null);
      expect(cubit.state.photos, {2: 'n'});
    });

    test('closing during load is safe', () async {
      hr.gate = Completer();
      final cubit = HrPeopleCubit(repository: hr, contacts: contacts);
      final load = cubit.load();
      await cubit.close();
      hr.gate!.complete();
      await load;
    });
  });

  group('card', () {
    final versions = <String?>[];

    HrCardCubit create() {
      versions.clear();
      final cubit = HrCardCubit(
        repository: hr,
        inventory: equipment,
        userId: 1,
        year: 2026,
        onPhoto: versions.add,
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('loads every part', () async {
      final cubit = create();
      await cubit.load();
      final state = cubit.state;
      expect(state.loading, isFalse);
      expect(state.documentCount, 5);
      expect(state.absences.length, 3);
      expect(state.errors, isEmpty);
      expect(equipment.queries.single.assignedTo, 1);
      expect(equipment.queries.single.limit, 100);
    });

    test('one failed part does not hide the others', () async {
      hr.broken.addAll(['files', 'absences']);
      equipment.broken = true;
      final cubit = create();
      await cubit.load();
      expect(cubit.state.errors.keys, {
        HrPart.files,
        HrPart.absences,
        HrPart.equipment,
      });
      expect(cubit.state.requests, [leaveRequest]);
      expect(cubit.state.basis, [basisDocument]);
    });

    test('no schedule row means no schedule requests', () async {
      hr.employee = null;
      final cubit = create();
      await cubit.load();
      expect(cubit.state.employee, isNull);
      expect(hr.calls.where((call) => call.startsWith('absences')), isEmpty);
    });

    test('upload sends all files and shows what was saved', () async {
      final cubit = create();
      await cubit.load();
      HrUpload file(String name) => (path: '/$name', name: name, size: 1);
      expect(
        await cubit.upload(DossierSlot.orders, [file('a.pdf'), file('b.pdf')]),
        isNull,
      );
      expect(cubit.state.files.length, 5);
      expect(cubit.state.busy, isEmpty);
      hr.broken.add('upload orders d');
      expect(
        await cubit.upload(DossierSlot.orders, [file('c.pdf'), file('d.pdf')]),
        contains('Сбой'),
      );
      expect(cubit.state.files.last.name, 'c.pdf');
    });

    test('delete drops the file and the photo with it', () async {
      final cubit = create();
      await cubit.load();
      expect(await cubit.delete(contractFile), isNull);
      expect(cubit.state.files, [scanFile, mainPhoto]);
      expect(versions, isEmpty);
      expect(await cubit.delete(mainPhoto), isNull);
      expect(versions, [null]);
      hr.broken.add('delete');
      expect(await cubit.delete(scanFile), isNotNull);
      expect(cubit.state.files, [scanFile]);
    });

    test('a new photo changes the version', () async {
      final cubit = create();
      await cubit.load();
      expect(await cubit.uploadPhoto(Uint8List(3)), isNull);
      expect(versions, ['v2']);
      hr.broken.add('uploadPhoto');
      expect(await cubit.uploadPhoto(Uint8List(3)), isNotNull);
      expect(versions, ['v2']);
    });
  });

  group('photos', () {
    test('are cached, at most four at a time', () async {
      hr.gate = Completer();
      final photos = HrPhotos(hr);
      final loads = [for (var i = 0; i < 6; i++) photos.load(i, 'v')];
      final again = photos.load(0, 'v');
      await pumpEventQueue();
      expect(hr.calls.length, 4);
      hr.gate!.complete();
      expect((await Future.wait([...loads, again])).nonNulls.length, 7);
      expect(hr.calls.length, 6);
      expect(photos.ready(5, 'v'), isNotNull);
    });

    test('a failure is not remembered', () async {
      final photos = HrPhotos(hr);
      hr.broken.add('photo');
      expect(await photos.load(1, 'v'), isNull);
      hr.broken.clear();
      expect(await photos.load(1, 'v'), isNotNull);
    });
  });

  group('crop', () {
    const frame = Size(230, 200);

    test('covers the frame and stays inside the picture', () {
      const crop = PhotoCrop(image: Size(1000, 200), frame: frame);
      expect(crop.source, const Rect.fromLTWH(385, 0, 230, 200));
      final moved = crop.change(offset: const Offset(9999, 50));
      expect(moved.source.left, 0);
      expect(moved.placed.top, 0);
      final zoomed = crop.change(zoom: 9);
      expect(zoomed.zoom, maxPhotoZoom);
      expect(zoomed.source.width, closeTo(230 / 3, 0.01));
      expect(
        zoomed.change(offset: const Offset(0, 999)).change(zoom: 1).placed.top,
        0,
      );
    });

    testWidgets('gives a jpeg of the fixed size from the chosen part', (
      tester,
    ) async {
      final source = img.Image(width: 100, height: 50);
      for (final pixel in source) {
        pixel.setRgb(pixel.x < 50 ? 255 : 0, 0, pixel.x < 50 ? 0 : 255);
      }
      final jpeg = await tester.runAsync(() async {
        final image = await decodePhoto(img.encodePng(source));
        return cropPhoto(image, const Rect.fromLTWH(50, 5, 46, 40));
      });
      final result = img.decodeJpg(jpeg!)!;
      expect((result.width, result.height), (1150, 1000));
      final pixel = result.getPixel(600, 500);
      expect(pixel.b, greaterThan(240));
      expect(pixel.r, lessThan(15));
    });

    testWidgets('a broken picture is an error', (tester) async {
      await tester.runAsync(
        () => expectLater(
          decodePhoto(Uint8List.fromList([1, 2, 3])),
          throwsA(anything),
        ),
      );
    });
  });
}
