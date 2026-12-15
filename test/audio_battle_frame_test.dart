import 'package:flutter_test/flutter_test.dart';
import 'package:last_transfer/audio/game_sound.dart';
import 'package:last_transfer/battle.dart';

void main() {
  final hit = BattleShot('a', Zombie(['a', 'b']), '경비 초소');
  final before = AudioBattleFrame(0, 0, 5, 1, {hit});
  test('muted visual rebuilds do not create duplicate combat cues', () {
    expect(before.cuesSince(before, live: true), isEmpty);
    expect(
      AudioBattleFrame(0, 0, 5, 1, {hit}).cuesSince(before, live: true),
      isEmpty,
    );
    final next = BattleShot('a', hit.target, hit.tower);
    expect(AudioBattleFrame(0, 0, 5, 1, {next}).cuesSince(before, live: true), [
      'hit',
    ]);
  });
  test('boss arrivals, defeats, tower loss and breaches take priority', () {
    expect(AudioBattleFrame(1, 0, 5, 1, {}).cuesSince(before, live: true), [
      'boss-arrival',
    ]);
    expect(AudioBattleFrame(1, 1, 5, 1, {}).cuesSince(before, live: false), [
      'boss-down',
    ]);
    expect(AudioBattleFrame(0, 0, 5, 0, {}).cuesSince(before, live: true), [
      'tower-lost',
    ]);
    expect(AudioBattleFrame(0, 0, 4, 1, {}).cuesSince(before, live: true), [
      'breach',
    ]);
    expect(
      AudioBattleFrame(0, 0, 0, 1, {}).cuesSince(before, live: false),
      isEmpty,
    );
  });
}
