import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_transfer/main.dart';

void main() {
  testWidgets('메뉴에서 스테이지를 골라 타워를 건설한다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    await tester.pumpWidget(const LastTransferApp());
    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('스테이지'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('도전'));
    await tester.pump(const Duration(milliseconds: 400));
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
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('반월당'), findsWidgets);
    expect(find.textContaining('보스 출현까지'), findsOneWidget);
    await tester.tap(find.text('이 역에 배치 · 30코인'));
    await tester.pump();
    expect(find.textContaining('코인 90'), findsOneWidget);
    expect(find.text('경비 초소 배치됨'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.binding.setSurfaceSize(null);
  });
}
