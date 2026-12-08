import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_transfer/main.dart';

void main() {
  testWidgets('대구 지도를 불러와 타워를 배치하고 턴을 진행한다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    await tester.pumpWidget(const LastTransferApp());
    for (
      var i = 0;
      i < 100 && find.text('이 역에 배치 · 30코인').evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.text('반월당'), findsWidgets);
    expect(find.textContaining('코인 120'), findsOneWidget);
    await tester.tap(find.text('이 역에 배치 · 30코인'));
    await tester.pump();
    expect(find.textContaining('코인 90'), findsOneWidget);
    expect(find.text('경비 초소 배치됨'), findsOneWidget);
    await tester.tap(find.text('다음 턴'));
    await tester.pump();
    expect(find.textContaining('1턴'), findsOneWidget);
  });
}
