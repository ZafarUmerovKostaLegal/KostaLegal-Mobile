import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/app_toolbar_scaffold.dart';
import 'package:kosta_legal/core/widgets/floating_nav_bar.dart';
import 'package:kosta_legal/features/hr/domain/hr_logic.dart';
import 'package:kosta_legal/features/hr/presentation/bloc/hr_people_cubit.dart';
import 'package:kosta_legal/features/hr/presentation/hr_ui.dart';
import 'package:kosta_legal/features/hr/presentation/pages/hr_page.dart';
import 'package:kosta_legal/features/hr/presentation/pages/photo_crop_page.dart';

import '../../support/fake_file_device.dart';
import 'hr_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  late FakeHr hr;
  late FakeExtensions contacts;
  late FakeEquipment equipment;
  late FakeFileDevice device;
  late int schedules;

  setUp(() {
    hr = FakeHr();
    contacts = FakeExtensions();
    equipment = FakeEquipment();
    device = FakeFileDevice();
    schedules = 0;
  });

  Future<void> open(
    WidgetTester tester, {
    String? person,
    String? tab,
    Size size = const Size(360, 780),
    double scale = 1,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.light,
        home: BlocProvider(
          create: (_) =>
              HrPeopleCubit(repository: hr, contacts: contacts)..load(),
          child: HrPage(
            env: HrEnv(
              repository: hr,
              inventory: equipment,
              device: device,
              readFile: (_) async => samplePhoto,
              now: () => DateTime(2026, 5),
            ),
            onOpenSchedule: () => schedules++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (person != null) {
      await tester.tap(find.text(person));
      await tester.pumpAndSettle();
    }
    if (tab != null) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> settleImage(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final variant = TargetPlatformVariant.only(platform);

    group('${platform.name}:', () {
      testWidgets('people, counts, search and reset', (tester) async {
        await open(tester);
        expect(find.text('Семён Орлов'), findsOneWidget);
        expect(find.text('Уволенный'), findsNothing);
        expect(find.text('С фото'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'юрист');
        await tester.pumpAndSettle();
        expect(find.text('Семён Орлов'), findsNothing);
        expect(find.text('Анна Белова'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'никто');
        await tester.pumpAndSettle();
        expect(find.text('Никого не нашли'), findsOneWidget);
        await tap(tester, find.text('Сбросить'));
        expect(find.text('Семён Орлов'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('search and tools sit at the bottom', (tester) async {
        await open(tester);
        final bar = tester.getRect(find.byType(AppBottomToolbar));
        expect(bar.bottom, 780);
        for (final tool in [
          find.byType(TextField),
          find.byTooltip('Фильтр и сортировка'),
          find.byTooltip('График отпусков'),
        ]) {
          expect(tester.getRect(tool).top, greaterThan(bar.top));
        }
        await tap(tester, find.byTooltip('График отпусков'));
        expect(schedules, 1);
      }, variant: variant);

      testWidgets('filter by position and sort', (tester) async {
        await open(tester);
        await tap(tester, find.byTooltip('Фильтр и сортировка'));
        await tap(tester, find.text('Все должности'));
        await tap(tester, find.text('Юрист').last);
        await tap(tester, find.text('По имени'));
        await tap(tester, find.text('Сначала новые'));
        await tap(tester, find.text('Показать'));
        expect(find.text('Анна Белова'), findsOneWidget);
        expect(find.text('Семён Орлов'), findsNothing);
        final cubit = BlocProvider.of<HrPeopleCubit>(
          tester.element(find.text('Анна Белова')),
        );
        expect(
          cubit.state.filter,
          const HrFilter(position: 'Юрист', sort: HrSort.newest),
        );
        await tap(tester, find.byTooltip('Фильтр и сортировка'));
        await tap(tester, find.text('Сбросить'));
        expect(find.text('Семён Орлов'), findsOneWidget);
      }, variant: variant);

      testWidgets('a failed list offers a retry', (tester) async {
        hr.broken.add('people');
        await open(tester);
        expect(find.text('Сбой: people'), findsOneWidget);
        hr.broken.clear();
        await tap(tester, find.text('Повторить'));
        expect(find.text('Семён Орлов'), findsOneWidget);
      }, variant: variant);

      testWidgets('profile shows the facts', (tester) async {
        await open(tester, person: 'Семён Орлов');
        expect(find.text('доб. 101'), findsOneWidget);
        expect(find.text('Менеджер'), findsOneWidget);
        expect(find.text('37,5 ч'), findsOneWidget);
        expect(find.text('5 марта 2024'), findsOneWidget);
        expect(find.text('Сменить фото'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('profile names the person once and copies contacts', (
        tester,
      ) async {
        final copied = <Object?>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied.add((call.arguments as Map)['text']);
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await open(tester, person: 'Семён Орлов');
        expect(find.text('Семён Орлов'), findsOneWidget);
        await tap(tester, find.byTooltip('Скопировать почту'));
        expect(find.text('Почта скопирована'), findsOneWidget);
        await tap(tester, find.byTooltip('Скопировать номер'));
        expect(copied, ['orlov@kosta.test', '101']);
      }, variant: variant);

      testWidgets('photo opens large and closes', (tester) async {
        await open(tester, person: 'Семён Орлов');
        await tap(tester, find.byTooltip('Открыть фото'));
        expect(find.byType(Dialog), findsOneWidget);
        await tap(tester, find.bySemanticsLabel('Закрыть фото'));
        expect(find.byType(Dialog), findsNothing);
      }, variant: variant);

      testWidgets('missing facts are named instead of a dash', (tester) async {
        await open(tester, person: 'Анна Белова');
        expect(find.text('Не назначена'), findsOneWidget);
        expect(find.text('Не задана'), findsOneWidget);
        expect(find.text('—'), findsNothing);
        expect(find.text('Загрузить фото'), findsOneWidget);
        expect(find.byTooltip('Открыть фото'), findsNothing);
      }, variant: variant);

      testWidgets('a lost photo is explained', (tester) async {
        hr.broken.add('photo');
        await open(tester, person: 'Семён Орлов');
        expect(find.textContaining('Не удалось показать фото'), findsOneWidget);
      }, variant: variant);

      testWidgets('documents open, upload and delete', (tester) async {
        await open(tester, person: 'Семён Орлов', tab: 'Документы');
        await tap(tester, find.text('Договор.pdf'));
        expect(find.text('Страницы PDF'), findsOneWidget);
        await tap(tester, find.byTooltip('Скачать'));
        expect(device.saved, ['Договор.pdf']);
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        device.files = const [
          (path: '/a.pdf', name: 'a.pdf', size: 10),
          (path: '/b.zip', name: 'b.zip', size: 10),
        ];
        await tap(tester, find.byTooltip('Загрузить: Приказы'));
        await tap(tester, find.text('Файл').last);
        expect(hr.calls, contains('upload orders a.pdf'));
        expect(find.text('a.pdf'), findsOneWidget);
        expect(find.textContaining('не принимается'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        await tap(tester, find.byTooltip('Действия: Договор.pdf'));
        expect(find.text('Сделать главным фото'), findsNothing);
        await tap(tester, find.text('Удалить'));
        expect(find.textContaining('Вернуть его нельзя'), findsOneWidget);
        await tap(tester, find.text('Удалить').last);
        expect(hr.calls, contains('delete c1'));
        expect(find.text('Договор.pdf'), findsNothing);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('leave form and basis document open', (tester) async {
        await open(tester, person: 'Семён Орлов', tab: 'Документы');
        await tap(tester, find.textContaining('14 дней'));
        expect(hr.calls.last, 'application 9');
        expect(find.text('Страницы PDF'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tap(tester, find.text('Справка.txt'));
        expect(find.text('Basis text'), findsOneWidget);
      }, variant: variant);

      testWidgets('a scan becomes the main photo', (tester) async {
        await open(tester, person: 'Семён Орлов', tab: 'Документы');
        await tap(tester, find.byTooltip('Действия: Паспорт.png'));
        await tester.tap(find.text('Сделать главным фото'));
        await settleImage(tester);
        expect(find.byKey(const ValueKey('crop-frame')), findsOneWidget);
        await tester.drag(
          find.byKey(const ValueKey('crop-frame')),
          const Offset(20, 10),
        );
        await tester.pump();
        await tester.tap(find.text('Сохранить фото'));
        await settleImage(tester);
        expect(hr.calls, contains('uploadPhoto 1'));
        expect(img.decodeJpg(hr.uploaded!)!.width, 1150);
        expect(find.byType(PhotoCropPage), findsNothing);
        expect(hr.calls, contains('photo 1 v2'));
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('a failed photo upload keeps the crop open', (tester) async {
        hr.broken.add('uploadPhoto');
        await open(tester, person: 'Семён Орлов');
        await tap(tester, find.text('Сменить фото'));
        await tester.tap(find.text('Фото из галереи'));
        await settleImage(tester);
        await tester.tap(find.text('Сохранить фото'));
        await settleImage(tester);
        expect(find.text('Сбой: uploadPhoto 1'), findsOneWidget);
        expect(find.byType(PhotoCropPage), findsOneWidget);
      }, variant: variant);

      testWidgets('the last row is not hidden by the floating bar', (
        tester,
      ) async {
        await open(tester, person: 'Семён Орлов', tab: 'Документы');
        await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(
          tester.getBottomLeft(find.text('Справка.txt')).dy,
          lessThan(tester.getTopLeft(find.byType(FloatingNavBar)).dy),
        );
      }, variant: variant);

      testWidgets('equipment and leave', (tester) async {
        await open(tester, person: 'Семён Орлов', tab: 'Техника');
        expect(find.text('KL-7 · S/N SN55'), findsOneWidget);
        expect(find.text('KL-8'), findsOneWidget);
        expect(find.text('В ремонте'), findsOneWidget);
        await tap(tester, find.text('Отпуска'));
        expect(find.text('Июль, две недели'), findsOneWidget);
        expect(find.textContaining('6–7 июля'), findsOneWidget);
        expect(find.textContaining('Больничный'), findsOneWidget);
        await tap(tester, find.text('Открыть график отпусков'));
        expect(schedules, 1);
        expect(find.byType(HrPage), findsOneWidget);
      }, variant: variant);

      testWidgets('failed parts say so instead of looking empty', (
        tester,
      ) async {
        hr.broken.addAll(['files', 'requests', 'employee']);
        equipment.broken = true;
        await open(tester, person: 'Семён Орлов', tab: 'Документы');
        expect(find.textContaining('Сбой'), findsNWidgets(3));
        expect(find.text('Заявок пока нет'), findsNothing);
        await tap(tester, find.text('Техника'));
        expect(find.text('Склад недоступен'), findsOneWidget);
        await tap(tester, find.text('Отпуска'));
        expect(find.textContaining('Сбой: employee'), findsOneWidget);
      }, variant: variant);

      testWidgets('someone outside the schedule', (tester) async {
        hr.employee = null;
        await open(tester, person: 'Семён Орлов', tab: 'Отпуска');
        expect(find.textContaining('нет в графике отпусков'), findsOneWidget);
      }, variant: variant);

      testWidgets('fits narrow screens with large text and wide ones', (
        tester,
      ) async {
        for (final (size, scale) in [
          (const Size(320, 640), 1.4),
          (const Size(1100, 800), 1.0),
        ]) {
          await open(tester, size: size, scale: scale);
          expect(tester.takeException(), isNull);
          await tap(tester, find.byTooltip('Фильтр и сортировка'));
          await tap(tester, find.text('Показать'));
          await tap(tester, find.text('Семён Орлов'));
          for (final tab in ['Документы', 'Техника', 'Отпуска', 'Профиль']) {
            await tester.tap(find.text(tab).last);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '$size $tab');
          }
          await tap(tester, find.text('Сменить фото'));
          await tester.tap(find.text('Фото из галереи'));
          await settleImage(tester);
          expect(find.byKey(const ValueKey('crop-frame')), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }, variant: variant);
    });
  }
}
