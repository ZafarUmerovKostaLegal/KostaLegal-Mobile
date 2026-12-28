import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/widgets/app_check_side.dart';

void main() {
  Future<BorderSide?> side(WidgetTester tester) async {
    BorderSide? result;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          result = appCheckSide(context);
          return const SizedBox();
        },
      ),
    );
    return result;
  }

  testWidgets('iOS gets a visible frame only while unchecked', (tester) async {
    final result = await side(tester) as WidgetStateBorderSide;
    expect(result.resolve({})!.width, 1.5);
    expect(result.resolve({WidgetState.selected})!.color, Colors.transparent);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Android keeps its own frame', (tester) async {
    expect(await side(tester), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
