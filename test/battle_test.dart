import 'package:flutter_test/flutter_test.dart';
import 'package:last_transfer/battle.dart';
import 'package:last_transfer/progression.dart';

void main() {
  final network = <String, dynamic>{
    'stations': {
      '반월당': {'lat': 35.0, 'lon': 128.0},
      '출발역': {'lat': 35.0, 'lon': 128.03},
    },
    'connections': [
      {
        'stations': ['반월당', '출발역'],
      },
    ],
  };
  test('시간이 흐르면 좀비가 이동하고 목표역이 점령된다', () {
    final battle = Battle(network);
    battle.update(40);
    expect(battle.status, 'lost');
    expect(Battle(network).lives, 5);
  });

  test('좀비 처치 코인을 받고 보스를 물리쳐야 승리한다', () {
    final battle = Battle(network, duration: 10, towerLevels: {'경비 초소': 10});
    expect(battle.place('출발역', '경비 초소'), isTrue);
    expect(battle.place('출발역', '경비 초소'), isFalse);
    battle.update(9);
    expect(battle.bossSpawned, isFalse);
    expect(battle.status, 'playing');
    expect(battle.coins, greaterThan(90));
    battle.update(20);
    expect(battle.bossSpawned, isTrue);
    expect(battle.status, 'won');
  });

  test('해금과 강화에 코인을 사용하고 10레벨을 넘지 않는다', () {
    final progress = Progression();
    expect(progress.unlock('관통 포대'), isTrue);
    expect(progress.coins, 20);
    expect(progress.upgrade('관통 포대'), isFalse);
    progress.coins = 10000;
    for (var i = 0; i < 9; i++) {
      expect(progress.upgrade('관통 포대'), isTrue);
    }
    expect(progress.levels['관통 포대'], 10);
    expect(progress.upgrade('관통 포대'), isFalse);
  });
}
