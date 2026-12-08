import 'package:flutter_test/flutter_test.dart';
import 'package:last_transfer/battle.dart';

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
  test('적을 놓치면 점령되고 새 시도로 다시 시작한다', () {
    final battle = Battle(network);
    for (var i = 0; i < 25 && battle.status == 'playing'; i++) {
      battle.advance();
    }
    expect(battle.status, 'lost');
    expect(Battle(network).lives, 5);
  });

  test('배치 비용과 중복 역 제한을 적용하고 방어 시 승리한다', () {
    final battle = Battle(network);
    expect(battle.place('출발역', '경비 초소'), isTrue);
    expect(battle.place('출발역', '경비 초소'), isFalse);
    expect(battle.coins, 90);
    for (var i = 0; i < 20 && battle.status == 'playing'; i++) {
      battle.advance();
    }
    expect(battle.status, 'won');
  });
}
