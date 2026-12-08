import 'dart:math' as math;

class Zombie {
  Zombie(this.path);
  final List<String> path;
  int edge = 0;
  double progress = 0;
  int hp = 2;
}

class Battle {
  Battle(this.network) {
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
  final placements = <String, String>{};
  int coins = 120;
  int turn = 0;
  int lives = 5;
  String status = 'playing';
  String message = '타워를 배치하고 턴을 진행하세요.';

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
    message = '$station에 $type 배치';
    return true;
  }

  void advance() {
    if (status != 'playing') return;
    turn++;
    if (turn <= 10 && turn.isOdd) {
      final index = ((turn - 1) ~/ 2) % origins.length;
      zombies.add(Zombie(pathFrom(origins[index])));
    }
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
        zombie.hp -= entry.key == '반월당' ? (turn % 4 == 0 ? 1 : 0) : 1;
      }
    }
    final killed = zombies.where((z) => z.hp <= 0).length;
    coins += killed * 15;
    zombies.removeWhere((z) => z.hp <= 0);
    for (final zombie in zombies) {
      var movement = 2.0;
      while (movement > 0 && zombie.edge < zombie.path.length - 1) {
        final length = distance(
          zombie.path[zombie.edge],
          zombie.path[zombie.edge + 1],
        );
        final remaining = length - zombie.progress;
        if (movement < remaining) {
          zombie.progress += movement;
          movement = 0;
        } else {
          movement -= remaining;
          zombie.edge++;
          zombie.progress = 0;
        }
      }
    }
    final reached = zombies.where((z) => z.edge == z.path.length - 1).length;
    lives -= reached;
    zombies.removeWhere((z) => z.edge == z.path.length - 1);
    if (lives <= 0) {
      status = 'lost';
      message = '반월당이 점령되었습니다.';
    } else if (turn >= 10 && zombies.isEmpty) {
      status = 'won';
      message = '모든 좀비를 막아냈습니다!';
    } else {
      message = '$turn턴 · 처치 $killed · 도착 $reached';
    }
  }
}
