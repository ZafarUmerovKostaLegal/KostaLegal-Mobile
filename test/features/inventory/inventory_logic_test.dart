import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/inventory/domain/equipment_qr.dart';
import 'package:kosta_legal/features/inventory/domain/equipment_score.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_card.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_logic.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_models.dart';
import 'package:kosta_legal/features/inventory/domain/laptop_ram.dart';
import 'package:kosta_legal/features/inventory/domain/monitor_specs.dart';

import 'inventory_test_support.dart';

const _monitorNotes =
    'diagonal: 23.8"\nresolution: 1920x1080\nrefresh: 75\npanel: IPS\n'
    'ports: HDMI, VGA\nvesa: yes\n---\nОфисный';

void main() {
  group('доступ', () {
    test('править технику могут четыре роли, как в вебе', () {
      for (final role in [
        'Главный администратор',
        'Администратор',
        'IT отдел',
        'Партнёр',
        'Офис-менеджер',
        ' офис  менеджер ',
      ]) {
        expect(InventoryAccess.forRole(role).canEdit, isTrue, reason: role);
      }
      for (final role in ['Юрист', 'Бухгалтер', '', null]) {
        expect(InventoryAccess.forRole(role).canEdit, isFalse, reason: role);
      }
    });

    test('категориями управляют администратор и IT отдел', () {
      expect(InventoryAccess.forRole('IT отдел').canManageCategories, isTrue);
      expect(
        InventoryAccess.forRole('Главный администратор').canManageCategories,
        isTrue,
      );
      expect(
        InventoryAccess.forRole('Администратор').canManageCategories,
        isTrue,
      );
      expect(InventoryAccess.forRole('Партнер').canManageCategories, isFalse);
      expect(
        InventoryAccess.forRole('Офис менеджер').canManageCategories,
        isFalse,
      );
    });
  });

  group('оценка техники', () {
    test('балл зависит от возраста', () {
      final expected = {
        0.0: 10,
        0.5: 9,
        1.0: 8,
        1.5: 7,
        2.0: 6,
        3.0: 5,
        4.0: 4,
        5.0: 3,
        6.0: 2,
        8.0: 1,
        30.0: 1,
      };
      expected.forEach(
        (age, score) =>
            expect(equipmentScoreFromAge(age), score, reason: '$age'),
      );
    });

    test('дата покупки важнее диапазона, без даты оценка примерная', () {
      final exact = resolveEquipmentScore('E', DateTime(2026, 8), testNow)!;
      expect((exact.score, exact.exact), (10, true));
      final rough = resolveEquipmentScore(' c ', null, testNow)!;
      expect((rough.score, rough.exact, rough.tier.code), (6, false, 'C'));
      expect(resolveEquipmentScore('Z', null), isNull);
      expect(resolveEquipmentScore(null, null), isNull);
    });

    test('покупка в будущем считается новой техникой', () {
      expect(resolveEquipmentScore(null, DateTime(2030), testNow)!.score, 10);
    });
  });

  group('фильтр и сортировка по баллам', () {
    final items = [
      testItem(uuid: 'none'),
      testItem(uuid: 'c', equipmentClass: 'C'),
      testItem(uuid: 'a', equipmentClass: 'A'),
      testItem(uuid: 'c2', equipmentClass: 'C'),
    ];
    List<String> ids(InventoryFilters filters) => [
      for (final i in applyScoreFilters(items, filters, testNow)) i.uuid,
    ];

    test('техника без оценки всегда в конце, порядок равных сохраняется', () {
      expect(ids(const InventoryFilters(sort: ScoreSort.desc)), [
        'a',
        'c',
        'c2',
        'none',
      ]);
      expect(ids(const InventoryFilters(sort: ScoreSort.asc)), [
        'c',
        'c2',
        'a',
        'none',
      ]);
    });

    test('фильтр по баллу оставляет точное совпадение', () {
      expect(ids(const InventoryFilters(score: 6)), ['c', 'c2']);
      expect(ids(const InventoryFilters(score: 1)), isEmpty);
    });
  });

  test('счётчик фильтров не учитывает категорию', () {
    const filters = InventoryFilters(
      categoryId: 3,
      status: 'repair',
      includeArchived: true,
    );
    expect(filters.extraCount, 2);
    expect(filters.isEmpty, isFalse);
    expect(filters.withCategory(null).categoryId, isNull);
    expect(filters.withCategory(null).status, 'repair');
    expect(const InventoryFilters().isEmpty, isTrue);
  });

  group('ОЗУ ноутбуков', () {
    String? hint(
      String name, {
      String notes = '',
      String serial = '',
      String number = 'n1',
      String category = 'Ноутбуки',
    }) => laptopRamHint(
      testItem(
        name: name,
        description: notes,
        serialNumber: serial,
        number: number,
      ),
      category,
    );

    test('объём читается из заметок', () {
      expect(parseRamGb('ОЗУ: 7.7 ГБ\nДиск: 238.5 ГБ'), 7.7);
      expect(parseRamGb('RAM 16 GB'), 16);
      expect(parseRamGb('Диск 512 ГБ'), isNull);
    });

    test('слот есть у ThinkPad, ProBook и Aspire A515-57', () {
      expect(
        hint('LENOVO 20TD006LUE', notes: 'ОЗУ: 7.7 ГБ'),
        'Сейчас ≈ 7,7 ГБ. В этой модели есть слот SODIMM — планку можно '
        'добавить или заменить.',
      );
      expect(hint('LENOVO SL11B03796', serial: 'PF3HLAXD'), isNotNull);
      expect(hint('HP ProBook 450 G9'), startsWith('В этой модели'));
      expect(hint('Acer Aspire A515-57'), isNotNull);
    });

    test('распаянная память и другие категории без метки', () {
      expect(hint('HP Envy x360'), isNull);
      expect(hint('HP omnibook'), isNull);
      expect(hint('Acer Aspire A515-58M'), isNull);
      expect(hint('HP ProBook', notes: 'LPDDR5 16 ГБ'), isNull);
      expect(hint('HP ProBook', notes: 'память распаяна'), isNull);
      expect(hint('HP ProBook', category: 'Настольные ПК'), isNull);
    });
  });

  group('характеристики монитора', () {
    const specs = MonitorSpecs(
      diagonal: '27',
      resolution: '2560×1440',
      refresh: '144',
      panel: 'IPS',
      ports: ['HDMI', 'DisplayPort'],
      vesa: true,
      curved: false,
    );

    test('категория определяется по названию', () {
      expect(isMonitorCategory('Мониторы'), isTrue);
      expect(isMonitorCategory('Ноутбуки'), isFalse);
      expect(isMonitorCategory(null), isFalse);
    });

    test('блок записывается в том же виде, что и в вебе, и читается', () {
      final text = formatMonitorDescription(specs, 'Dell U2720Q');
      expect(
        text,
        '--- монитор ---\nДиагональ: 27"\nРазрешение: 2560×1440\n'
        'Частота: 144 Гц\nПанель: IPS\nРазъёмы: HDMI, DisplayPort\n'
        'VESA: да\nИзогнутый: нет\n---\nDell U2720Q',
      );
      final parsed = parseMonitorDescription(text);
      expect(parsed.specs, specs);
      expect(parsed.notes, 'Dell U2720Q');
    });

    test('английские строки без блока тоже читаются', () {
      final parsed = parseMonitorDescription(_monitorNotes);
      expect(parsed.specs.diagonal, '23.8');
      expect(parsed.specs.resolution, '1920×1080');
      expect(parsed.specs.ports, ['HDMI', 'VGA']);
      expect(parsed.notes, 'Офисный');
    });

    test('обычный текст остаётся заметкой', () {
      final parsed = parseMonitorDescription('Стоит у окна');
      expect(parsed.specs.isEmpty, isTrue);
      expect(parsed.notes, 'Стоит у окна');
    });

    test('пустой блок не теряет заметку', () {
      final text = formatMonitorDescription(const MonitorSpecs(), 'У окна');
      expect(parseMonitorDescription(text).notes, 'У окна');
    });

    test('сводка перечисляет заполненное', () {
      expect(specs.summary, [
        '27"',
        '2560×1440',
        '144 Гц',
        'IPS',
        'HDMI, DisplayPort',
        'VESA',
      ]);
    });
  });

  group('QR-коды', () {
    test('пятьсот кодов по порядку', () {
      final codes = equipmentQrCodes();
      expect(codes.length, 500);
      expect((codes.first, codes.last), ('KL-EQ-0001', 'KL-EQ-0500'));
      expect(() => equipmentQrCode(501), throwsRangeError);
    });

    test('из камеры принимаются и ссылка, и сам код', () {
      expect(equipmentCodeFromScan(equipmentQrUrl('KL-EQ-0042')), 'KL-EQ-0042');
      expect(equipmentCodeFromScan(' kl-eq-0007 '), 'KL-EQ-0007');
      expect(equipmentCodeFromScan('KL-EQ-0501'), isNull);
      expect(equipmentCodeFromScan('https://example.com'), isNull);
      expect(equipmentCodeFromScan('x/inventory/tag/%E0%A4%A'), isNull);
    });
  });

  group('сотрудники', () {
    const people = [
      InventoryPerson(id: 1, name: 'Яна Орлова', position: 'Юрист'),
      InventoryPerson(id: 2, name: 'Алёна Белова', email: 'a@x.uz'),
      InventoryPerson(id: 3, name: 'Главный администратор'),
      InventoryPerson(id: 4, email: 'info@x.uz'),
      InventoryPerson(id: 5, name: 'Бывший', unavailable: true),
    ];

    test('служебные и архивные учётки скрыты, остальные по алфавиту', () {
      expect(visibleInventoryPeople(people).map((p) => p.id), [2, 1]);
    });

    test('поиск по имени, почте и должности', () {
      expect(searchInventoryPeople(people, 'алена').single.id, 2);
      expect(searchInventoryPeople(people, 'орлова юрист').single.id, 1);
      expect(searchInventoryPeople(people, ''), hasLength(5));
    });
  });

  test('категории идут по порядку, затем по имени', () {
    final sorted = sortInventoryCategories(const [
      InventoryCategory(id: 1, name: 'Ящики', sortOrder: 1),
      InventoryCategory(id: 2, name: 'Ноутбуки'),
      InventoryCategory(id: 3, name: 'Ёмкости'),
    ]);
    expect(sorted.map((c) => c.id), [3, 2, 1]);
  });

  test('проверка фото и обязательных полей', () {
    InventoryLocalFile file(String name, [int size = 1]) =>
        InventoryLocalFile(path: name, name: name, size: size);
    expect(inventoryPhotoError(file('a.JPG')), isNull);
    expect(inventoryPhotoError(file('a.heic')), isNotNull);
    expect(
      inventoryPhotoError(file('a.png', inventoryPhotoMaxBytes + 1)),
      contains('10 МБ'),
    );
    expect(
      inventoryDraftError(name: ' ', categoryId: 1, inventoryNumber: '1'),
      'Укажите название техники',
    );
    expect(
      inventoryDraftError(name: 'a', categoryId: null, inventoryNumber: '1'),
      'Выберите категорию',
    );
    expect(
      inventoryDraftError(name: 'a', categoryId: 1, inventoryNumber: ''),
      'Укажите инвентарный номер',
    );
  });

  group('карточка для выгрузки', () {
    final item = testItem(
      name: 'Монитор Xiaomi',
      number: 'mnx29',
      description: _monitorNotes,
      equipmentClass: 'A',
      photoPath: 'inventory/photos/x.jpg',
    );
    final input = InventoryCardInput(
      item: item,
      categoryName: 'Мониторы',
      statusLabel: 'На складе',
    );

    test('имя файла безопасное', () {
      expect(inventoryCardFileStem(item), 'mnx29_Монитор_Xiaomi');
      expect(
        inventoryCardFileStem(testItem(number: 'mnx29', name: 'a/b:c?')),
        'mnx29_a_b_c',
      );
    });

    test('текст содержит поля, характеристики и заметки', () {
      final text = buildInventoryCardText(input, testNow);
      expect(text, contains('Инв. номер: mnx29'));
      expect(text, contains('Категория: Мониторы'));
      expect(text, contains('Статус: На складе'));
      expect(text, contains('Оценка техники: 10/10'));
      expect(text, contains('• 23.8"'));
      expect(text, contains('PDF или Word'));
      expect(buildInventoryCard(input, testNow).notes, 'Офисный');
    });

    test('строка Excel повторяет колонки веба', () {
      final row = buildInventorySheetRows(
        InventorySheetInput(
          categoryName: 'Мониторы',
          items: [item],
          statusLabel: (_) => 'На складе',
          assigneeLabel: (_) => '',
        ),
        testNow,
      ).single;
      expect(row.length, inventorySheetColumns.length);
      expect(row[1], 'mnx29');
      expect(row[4], '10/10');
      expect(row[5], contains('приблизительно'));
      expect(row[10], contains('23.8'));
      expect(row[11], 'Офисный');
      expect(
        inventorySheetFileName('Мониторы / ТВ', testNow),
        'inventory_Мониторы_ТВ_2026-12-17.xlsx',
      );
    });
  });
}
