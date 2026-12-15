import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_transfer/ui/battle_view_state.dart';

void main() {
  const world = Size(1672, 919.6);

  test('phone rotation keeps the same world point and metres per pixel', () {
    final phone = BattleViewport(const Size(412, 630), world);
    final wide = BattleViewport(const Size(1180, 548), world);
    const station = Offset(721, 276);
    final old = phone.centered(station, 31);
    final now = wide.preserve(phone, old, 256);
    expect((wide.mapAt(now, wide.center) - station).distance, lessThan(.001));
    expect(wide.fit * now.getMaxScaleOnAxis(), closeTo(phone.fit * 31, .001));
    expect(wide.preserve(phone, Matrix4.identity(), 256), Matrix4.identity());
  });

  test('nested map dialogs do not let battle or sound resume early', () {
    final pause = BattlePause();
    pause.openDialog();
    pause.openDialog();
    expect(pause.suspended, isTrue);
    pause.closeDialog();
    expect(pause.suspended, isTrue);
    pause.closeDialog();
    expect(pause.suspended, isFalse);
  });

  test('closing a dialog never overrides a later background pause', () {
    final pause = BattlePause()..manual = true;
    final before = pause.backgroundCount;
    pause.openDialog();
    pause.background();
    pause.closeDialog();
    pause.startFromGuide(before);
    expect(pause.suspended, isTrue);
    pause.startFromGuide(pause.backgroundCount);
    expect(pause.suspended, isFalse);
  });

  test('web starts in 3D without an explicit flat preference', () {
    final map = BattleMapMode(supports3d: true);
    expect(map.display, BattleMapDisplay.loading3d);
    map.ready();
    expect(map.display, BattleMapDisplay.city3d);
    expect(map.wants3d, isTrue);
    expect(BattleMapMode(supports3d: false).display, BattleMapDisplay.flat);
    expect(
      BattleMapMode(supports3d: true, saved3d: false).display,
      BattleMapDisplay.flat,
    );
  });

  test('unavailable 3D stays flat until the player retries', () {
    final map = BattleMapMode(supports3d: true);
    map.fail();
    map.ready();
    expect(map.display, BattleMapDisplay.unavailable3d);
    expect(map.wants3d, isFalse);
    expect(map.toggle(), isTrue);
    expect(map.display, BattleMapDisplay.loading3d);
    map.ready();
    expect(map.display, BattleMapDisplay.city3d);
    map.fail();
    expect(map.display, BattleMapDisplay.unavailable3d);
  });

  test('flat chosen while 3D loads ignores subsequent load events', () {
    final map = BattleMapMode(supports3d: true);
    expect(map.toggle(), isFalse);
    map.ready();
    map.fail();
    expect(map.display, BattleMapDisplay.flat);
  });
}
