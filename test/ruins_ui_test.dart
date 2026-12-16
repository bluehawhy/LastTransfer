import 'dart:convert';

import 'package:flutter/widgets.dart' show Navigator, NavigatorState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_transfer/main.dart';
import 'package:last_transfer/ui/ruins_art.dart';

void main() {
  testWidgets('all ten scene images are bundled as WebP', (tester) async {
    expect(RuinsArt.values.length, 10);
    await tester.runAsync(() async {
      for (final art in RuinsArt.values) {
        final data = await rootBundle.load(RuinsImage.path(art));
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        expect(ascii.decode(bytes.sublist(0, 4)), 'RIFF');
        expect(ascii.decode(bytes.sublist(8, 12)), 'WEBP');
      }
    });
  });

  for (final (size, label) in [
    (const Size(320, 640), '좁은 모바일'),
    (const Size(1280, 850), '데스크톱'),
  ]) {
    testWidgets('$label: 이미지 메뉴, 무기고, 잠긴 작전 탐색', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      addTearDown(semantics.dispose);
      await tester.pumpWidget(const LastTransferApp());
      await tester.pumpAndSettle();

      Future<void> tapText(String text) async {
        final target = find.text(text).hitTestable().first;
        expect(target, findsOneWidget);
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      expect(find.text('최후의 환승역'), findsOneWidget);
      expect(find.byType(RuinsImage), findsWidgets);
      await tapText('작전 기록');
      expect(find.text('아직 작전 기록이 없습니다.'), findsOneWidget);
      await tapText('닫기');
      await tapText('방어 작전 시작');

      await tapText('타워 무기고');
      expect(find.text('방어선을 더 단단하게.'), findsOneWidget);
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      navigator.pop();
      await tester.pumpAndSettle();

      await tapText('작전 준비');
      expect(find.text('현재 작전 출전'), findsOneWidget);
      await tester.tap(find.byTooltip('다음 작전'));
      await tester.pumpAndSettle();
      expect(find.text('잠김'), findsWidgets);
      expect(find.text('현재 작전으로'), findsOneWidget);
      await tapText('현재 작전으로');
      expect(find.text('현재 작전 출전'), findsOneWidget);
    });
  }
}
