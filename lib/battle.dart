import 'dart:math' as math;

class Zombie {
  Zombie(this.path, {this.boss = false}) : hp = boss ? 24 : 2;
  final List<String> path;
  int edge = 0;
  double progress = 0;
  final bool boss;
  double hp;
}

// Short-lived visual feedback emitted only when an attack actually lands.
class BattleShot {
  BattleShot(this.station, this.target);
  final String station;
  final Zombie target;
  double remaining = .22;
}

class Battle {
  Battle(
    this.network, {
    this.duration = 30,
    this.towerLevels = const {},
    this.onCoinsChanged,
  }) {
    final nodes = network['stations'] as Map<String, dynamic>;
    for (final id in nodes.keys) {
      graph[id] = [];
    }
    for (final edge in network['connections'] as List) {
      final pair = edge['stations'] as List;
      graph[pair[0]]!.add(pair[1] as String);
      graph[pair[1]]!.add(pair[0] as String);
    }
    origins =
        graph.keys.where((id) => id != '반월당' && graph[id]!.length == 1).toList()
          ..sort();
  }

  final Map<String, dynamic> network;
  final Map<String, List<String>> graph = {};
  late final List<String> origins;
  final zombies = <Zombie>[];
  final shots = <BattleShot>[];
  final placements = <String, String>{};
  int coins = 120;
  final double duration;
  final Map<String, int> towerLevels;
  final void Function(int)? onCoinsChanged;
  double elapsed = 0;
  double _nextSpawn = 1;
  double _attackTimer = 0;
  bool bossSpawned = false;
  int lives = 5;
  String status = 'playing';
  String message = '역을 선택해 타워를 건설하세요.';

  double distance(String a, String b) {
    final stations = network['stations'] as Map<String, dynamic>;
    final x = stations[a];
    final y = stations[b];
    final lat1 = (x['lat'] as num).toDouble() * math.pi / 180;
    final lat2 = (y['lat'] as num).toDouble() * math.pi / 180;
    final dl = ((y['lon'] as num) - (x['lon'] as num)) * math.pi / 180;
    final v =
        math.pow(math.sin((lat2 - lat1) / 2), 2) +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dl / 2), 2);
    return 12742 * math.asin(math.sqrt(v));
  }

  List<String> pathFrom(String origin) {
    final distances = <String, double>{'반월당': 0};
    final next = <String, String>{};
    final remaining = graph.keys.toSet();
    while (remaining.isNotEmpty) {
      String? current;
      for (final id in remaining) {
        if (distances.containsKey(id) &&
            (current == null || distances[id]! < distances[current]!)) {
          current = id;
        }
      }
      if (current == null) break;
      remaining.remove(current);
      if (current == origin) break;
      for (final adjacent in graph[current]!) {
        final candidate = distances[current]! + distance(current, adjacent);
        if (candidate < (distances[adjacent] ?? double.infinity)) {
          distances[adjacent] = candidate;
          next[adjacent] = current;
        }
      }
    }
    final path = [origin];
    while (path.last != '반월당' && next.containsKey(path.last)) {
      path.add(next[path.last]!);
    }
    return path;
  }

  bool place(String station, String type) {
    if (status != 'playing' ||
        placements.containsKey(station) ||
        placements.length >= 12 ||
        coins < 30) {
      return false;
    }
    placements[station] = type;
    coins -= 30;
    onCoinsChanged?.call(coins);
    message = '$station에 $type 배치';
    return true;
  }

  void update(double dt) {
    if (status != 'playing' || dt <= 0 || origins.isEmpty) return;
    // Small steps keep attacks, spawns, and movement consistent after a long frame.
    while (dt > 0 && status == 'playing') {
      final step = math.min(dt, .2);
      dt -= step;
      elapsed += step;
      for (final shot in shots) {
        shot.remaining -= step;
      }
      shots.removeWhere((shot) => shot.remaining <= 0);
      if (elapsed >= _nextSpawn && _nextSpawn < duration) {
        final index = ((_nextSpawn - 1) ~/ 4) % origins.length;
        final path = pathFrom(origins[index]);
        if (path.last == '반월당') zombies.add(Zombie(path));
        _nextSpawn += 4;
      }
      if (!bossSpawned && elapsed >= duration) {
        final path = pathFrom(origins.first);
        if (path.last == '반월당') zombies.add(Zombie(path, boss: true));
        bossSpawned = true;
        message = '보스가 나타났습니다!';
      }
      _attackTimer += step;
      if (_attackTimer >= 1) {
        _attackTimer -= 1;
        for (final entry in placements.entries) {
          final targets = zombies
              .where(
                (z) =>
                    z.hp > 0 &&
                    (z.path[z.edge] == entry.key ||
                        (z.edge + 1 < z.path.length &&
                            z.path[z.edge + 1] == entry.key)),
              )
              .toList();
          final count = entry.value == '산탄 포대' ? 3 : 1;
          for (final zombie in targets.take(count)) {
            shots.add(BattleShot(entry.key, zombie));
            final level = towerLevels[entry.value] ?? 1;
            zombie.hp -=
                (1 + (level - 1) * .25) * (entry.key == '반월당' ? .3 : 1);
          }
        }
        final killed = zombies.where((z) => z.hp <= 0).toList();
        coins += killed.fold<int>(0, (sum, z) => sum + (z.boss ? 100 : 15));
        if (killed.isNotEmpty) onCoinsChanged?.call(coins);
        zombies.removeWhere((z) => z.hp <= 0);
      }
      for (final zombie in zombies) {
        var movement = (zombie.boss ? .2 : .5) * step;
        while (movement > 0 && zombie.edge < zombie.path.length - 1) {
          final length = distance(
            zombie.path[zombie.edge],
            zombie.path[zombie.edge + 1],
          );
          final remaining = length - zombie.progress;
          if (movement < remaining) {
            zombie.progress += movement;
            break;
          }
          movement -= remaining;
          zombie.edge++;
          zombie.progress = 0;
        }
      }
      final arrived = zombies
          .where((z) => z.edge == z.path.length - 1)
          .toList();
      if (arrived.any((z) => z.boss)) lives = 0;
      lives -= arrived.where((z) => !z.boss).length;
      zombies.removeWhere((z) => z.edge == z.path.length - 1);
      if (lives <= 0) {
        status = 'lost';
        message = '반월당이 점령되었습니다.';
      } else if (bossSpawned && zombies.isEmpty) {
        status = 'won';
        coins += 100;
        onCoinsChanged?.call(coins);
        message = '보스를 물리쳤습니다! 클리어 보상 100코인';
      }
    }
  }
}
