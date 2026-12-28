import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/text/keyboard_layout.dart';

void main() {
  test('query is tried in both layouts', () {
    expect(searchVariants(' Ghbdtn '), contains('привет'));
    expect(searchVariants('фдзрф'), contains('alpha'));
    expect(searchVariants('  '), isEmpty);
  });

  test('text matches whatever layout was on', () {
    expect(matchesSearch('Семён Орлов', searchVariants('семен')), isTrue);
    expect(matchesSearch('Семён Орлов', searchVariants('jhkjd')), isTrue);
    expect(matchesSearch('Alpha Group', searchVariants('фдзрф')), isTrue);
    expect(matchesSearch('Alpha Group', searchVariants('бета')), isFalse);
    expect(matchesSearch('Alpha Group', searchVariants('')), isTrue);
  });

  test('typed matches go first and are not repeated', () {
    const names = ['привет', 'ghbdtn', 'other'];
    List<String> find(String query) => [
      for (final name in names)
        if (name.contains(query)) name,
    ];
    expect(searchAnyLayout('ghbdtn', find), ['ghbdtn', 'привет']);
    expect(searchAnyLayout('', find), names);
  });
}
