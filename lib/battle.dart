import 'dart:math' as math;

class Zombie {
  Zombie(this.path, {this.kind = ZombieKind.commuter, double? hitPoints})
    : hp = hitPoints ?? (kind == ZombieKind.boss ? 24 : 2),
      maxHp = hitPoints ?? (kind == ZombieKind.boss ? 24 : 2);
  final List<String> path;
  int edge = 0;
  double progress = 0;
  final ZombieKind kind;
  bool get boss => kind == ZombieKind.boss;
  bool get crawler => kind == ZombieKind.crawler;
  double hp;
  final double maxHp;
  String? attackingTower;
  double towerAttackTimer = 0;
}

enum ZombieKind { commuter, crawler, boss }

enum BossReward { coins, towerPower, repair }

// Short-lived visual feedback emitted only when an attack actually lands.
class BattleShot {
  BattleShot(this.station, this.target, this.tower);
  final String station;
  final Zombie target;
  final String tower;
  static const duration = .32;
  double remaining = duration;
  double get progress => (1 - remaining / duration).clamp(0, 1);
}

class Battle {
  Battle(
    this.network, {
    this.duration = 100,
    this.towerLevels = const {},
    this.onCoinsChanged,
  }) {
    final nodes = network['stations'] as Map<String, dynamic>;
    final names = <String, int>{};
    for (final id in nodes.keys) {
      graph[id] = [];
      final name = nodes[id]['name'] as String? ?? id;
      names[name] = (names[name] ?? 0) + 1;
      _labels[id] = name;
    }
    for (final id in nodes.keys) {
      final name = _labels[id]!;
      if (names[name]! > 1) {
        _labels[id] = "$name (${(nodes[id]['lines'] as List).join('·')})";
      }
    }
    for (final edge in network['connections'] as List) {
      final pair = (edge['stations'] as List).cast<String>();
      final a = pair.first;
      final b = pair.last;
      graph[a]!.add(b);
      graph[b]!.add(a);
      _connections[(a, b)] = _connections[(b, a)] = edge;
    }
    _buildRoutes();
    // City-only maps can have entry points at a municipal boundary that
    // are also through stations. The campaign defines these per target.
    final planned = (network['spawn_station_ids'] as List?)?.cast<String>();
    final candidates = planned ?? graph.keys.where((id) => graph[id]!.length == 1);
    origins = candidates.where(_nextHop.containsKey).toSet().toList()..sort();
    if (planned != null && origins.isEmpty) {
      throw FormatException('목표역으로 연결된 유입점 없음: $targetStationId');
    }
  }

  String get targetStationId => network['target_candidate'] as String? ?? '반월당';
  final Map<String, dynamic> network;
  final Map<String, List<String>> graph = {};
  late final List<String> origins;
  final _labels = <String, String>{};
  String stationLabel(String id) => _labels[id] ?? id;
  String get targetLabel => stationLabel(targetStationId);

  final _connections = <(String, String), Map<String, dynamic>>{};
  final _nextHop = <String, String>{};
  final _ranges = <String, Map<String, int>>{};
  final zombies = <Zombie>[];
  final shots = <BattleShot>[];
  final placements = <String, String>{};
  final towerHealth = <String, double>{};
  int coins = 120;
  int earnedCoins = 0;
  final double duration;
  final Map<String, int> towerLevels;
  final void Function(int)? onCoinsChanged;
  double elapsed = 0;
  double _nextSpawn = 1;
  double _attackTimer = 0;
  static const zombieLimit = 50;
  static const zombieSpawnInterval = 2.0;
  static const bossTimeLimit = 40.0;
  static const towerMaxHealth = 100.0;
  static const towerAttackInterval = 1.0;
  static const bossSpawnTimes = <double>[25, 50, 75, 100];
  int bossesSpawned = 0;
  int bossesDefeated = 0;
  int pendingBossRewards = 0;
  double? bossDeadline;
  double towerDamageBonus = 0;
  int lives = 5;

  bool get bossSpawned => bossDeadline != null;
  int get activeZombieCount => zombies.where((zombie) => zombie.hp > 0).length;
  double get bossTimeRemaining =>
      math.max(0.0, (bossDeadline ?? elapsed) - elapsed);
  double get nextBossIn => bossesSpawned >= bossSpawnTimes.length
      ? 0.0
      : math.max(0.0, bossSpawnTimes[bossesSpawned] - elapsed);

  String status = 'playing';
  String message = '역을 선택해 타워를 건설하세요.';

  void claimBossReward(BossReward reward) {
    if (pendingBossRewards <= 0 || status != 'playing') return;
    pendingBossRewards--;
    switch (reward) {
      case BossReward.coins:
        coins += 100;
        earnedCoins += 100;
        onCoinsChanged?.call(coins);
        message = '보상: 코인 100개';
        break;
      case BossReward.towerPower:
        towerDamageBonus += .25;
        message = '보상: 모든 타워 공격력 25% 증가';
        break;
      case BossReward.repair:
        lives = math.min(5, lives + 1);
        message = '보상: 목표역 내구도 회복';
        break;
    }
    _checkEndState();
  }

  int towerRange(String name) => switch (name) {
    '경비 초소' => 2,
    '산탄 포대' || '선로 차단기' => 1,
    '전자기 교란기' || '조명탄 발사대' => 2,
    '신호 감시탑' || '관통 포대' => 3,
    _ => 1,
  };

  Map<String, int> _stationHops(String origin) {
    final distances = <String, int>{origin: 0};
    final queue = <String>[origin];
    for (var i = 0; i < queue.length; i++) {
      final current = queue[i];
      for (final adjacent in graph[current] ?? const <String>[]) {
        if (distances.containsKey(adjacent)) continue;
        distances[adjacent] = distances[current]! + 1;
        queue.add(adjacent);
      }
    }
    return distances;
  }

  bool _segmentInRange(String station, Zombie zombie, int range) {
    if (zombie.attackingTower == station) return true;
    if (zombie.edge + 1 >= zombie.path.length) return false;
    final hops = _ranges.putIfAbsent(station, () => _stationHops(station));
    final a = hops[zombie.path[zombie.edge]] ?? 999;
    final b = hops[zombie.path[zombie.edge + 1]] ?? 999;
    return math.min(a, b) < range;
  }

  bool isUnderground(Zombie zombie) {
    if (zombie.edge + 1 >= zombie.path.length) return false;
    final from = zombie.path[zombie.edge];
    final to = zombie.path[zombie.edge + 1];
    final edge = _connections[(from, to)];
    if (edge == null) return false;
    final aligned = edge['stations'][0] == from;
    final length = distance(from, to);
    final progress = length <= 0
        ? 0.0
        : (zombie.progress / length).clamp(0, 1);
    final fraction = aligned ? progress : 1 - progress;
    for (final profile in (edge['track_profile'] as Map? ?? const {}).values) {
      final type = profile['type'] as String;
      if (type == 'underground') return true;
      if (type == 'mixed') {
        final sections = profile['game_sections'] as List;
        final split = (sections[0]['fraction'] as num).toDouble();
        final firstUnderground = sections[0]['type'] == 'underground';
        if (fraction < split ? firstUnderground : !firstUnderground) {
          return true;
        }
      }
    }
    return false;
  }

  bool isHidden(Zombie zombie) =>
      zombie.crawler && zombie.attackingTower == null && isUnderground(zombie);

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

  // One shortest-path tree per operation, shared by all waves and bosses.
  void _buildRoutes() {
    final distances = <String, double>{targetStationId: 0};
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
      for (final adjacent in graph[current]!) {
        final candidate = distances[current]! + distance(current, adjacent);
        if (candidate < (distances[adjacent] ?? double.infinity)) {
          distances[adjacent] = candidate;
          _nextHop[adjacent] = current;
        }
      }
    }
  }

  List<String> pathFrom(String origin) {
    final path = [origin];
    while (path.last != targetStationId && _nextHop.containsKey(path.last)) {
      path.add(_nextHop[path.last]!);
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
    towerHealth[station] = towerMaxHealth;
    coins -= 30;
    onCoinsChanged?.call(coins);
    message = '${stationLabel(station)}에 $type 배치';
    return true;
  }

  void update(double dt) {
    if (status != 'playing' || dt <= 0 || origins.isEmpty) return;
    // Small steps keep attacks, spawns, and movement consistent after a long frame.
    while (dt > 0 && status == 'playing') {
      final step = math.min(dt, .2);
      dt -= step;
      elapsed += step;
      if (bossDeadline != null &&
          elapsed >= bossDeadline! &&
          zombies.any((zombie) => zombie.boss)) {
        status = 'lost';
        message = '제한 시간 안에 보스를 처치하지 못했습니다.';
        break;
      }
      for (final shot in shots) {
        shot.remaining -= step;
      }
      shots.removeWhere((shot) => shot.remaining <= 0);
      if (elapsed >= _nextSpawn && _nextSpawn < duration) {
        final spawnIndex = ((_nextSpawn - 1) / zombieSpawnInterval).floor();
        final index = spawnIndex % origins.length;
        final path = pathFrom(origins[index]);
        if (path.last == targetStationId) {
          final kind = spawnIndex % 4 == 3
              ? ZombieKind.crawler
              : ZombieKind.commuter;
          zombies.add(Zombie(path, kind: kind));
        }
        _nextSpawn += zombieSpawnInterval;
      }
      if (bossesSpawned < bossSpawnTimes.length &&
          elapsed >= bossSpawnTimes[bossesSpawned]) {
        final path = pathFrom(origins[bossesSpawned % origins.length]);
        if (path.last == targetStationId) {
          final bossHp = 30 + bossesSpawned * 20;
          zombies.add(
            Zombie(path, kind: ZombieKind.boss, hitPoints: bossHp.toDouble()),
          );
        }
        bossesSpawned++;
        bossDeadline = bossSpawnTimes[bossesSpawned - 1] + bossTimeLimit;
        message = '보스 $bossesSpawned/4 출현! ${bossTimeLimit.ceil()}초 안에 처치하세요.';
      }
      _attackTimer += step;
      if (_attackTimer >= 1) {
        _attackTimer -= 1;
        for (final entry in placements.entries) {
          final targets = zombies
              .where(
                (z) =>
                    z.hp > 0 &&
                    !isHidden(z) &&
                    _segmentInRange(entry.key, z, towerRange(entry.value)),
              )
              .toList();
          final count = entry.value == '산탄 포대' ? 3 : 1;
          for (final zombie in targets.take(count)) {
            shots.add(BattleShot(entry.key, zombie, entry.value));
            final level = towerLevels[entry.value] ?? 1;
            zombie.hp -=
                (1 + (level - 1) * .25) *
                (1 + towerDamageBonus) *
                (entry.key == targetStationId ? .3 : 1);
          }
        }
        final killed = zombies.where((z) => z.hp <= 0).toList();
        final defeatedBosses = killed.where((zombie) => zombie.boss).length;
        final reward = killed.where((z) => !z.boss).length * 15;
        earnedCoins += reward;
        coins += reward;
        if (defeatedBosses > 0) {
          bossesDefeated += defeatedBosses;
          pendingBossRewards += defeatedBosses;
          bossDeadline = null;
          message = '보스를 격파했습니다. 보상을 선택하세요.';
        }
        if (killed.any((zombie) => !zombie.boss)) onCoinsChanged?.call(coins);
        zombies.removeWhere((z) => z.hp <= 0);
      }
      for (final zombie in zombies) {
        final targetStation = zombie.attackingTower;
        if (targetStation != null) {
          final targetHealth = towerHealth[targetStation];
          if (placements.containsKey(targetStation) &&
              targetHealth != null &&
              targetHealth > 0) {
            zombie.towerAttackTimer += step;
            while (zombie.towerAttackTimer >= towerAttackInterval) {
              zombie.towerAttackTimer -= towerAttackInterval;
              final damage = zombie.boss
                  ? 25.0
                  : zombie.crawler
                  ? 8.0
                  : 10.0;
              final remaining = (towerHealth[targetStation] ?? 0) - damage;
              if (remaining <= 0) {
                final destroyedTower = placements.remove(targetStation);
                towerHealth.remove(targetStation);
                zombie.attackingTower = null;
                zombie.towerAttackTimer = 0;
                message = '${stationLabel(targetStation)}의 $destroyedTower가 파괴되었습니다.';
                break;
              }
              towerHealth[targetStation] = remaining;
            }
            if (zombie.attackingTower != null) continue;
          } else {
            zombie.attackingTower = null;
            zombie.towerAttackTimer = 0;
          }
        }

        final currentStation = zombie.path[zombie.edge];
        if (zombie.progress <= 0 && placements.containsKey(currentStation)) {
          zombie.attackingTower = currentStation;
          zombie.towerAttackTimer = 0;
          continue;
        }

        var movement = (zombie.boss ? .07 : .175) * step;
        while (movement > 0 && zombie.edge < zombie.path.length - 1) {
          final speed = isUnderground(zombie) && zombie.crawler ? 1.25 : 1.0;
          final scaledMovement = movement * speed;
          final length = distance(
            zombie.path[zombie.edge],
            zombie.path[zombie.edge + 1],
          );
          final remaining = length - zombie.progress;
          if (scaledMovement < remaining) {
            zombie.progress += scaledMovement;
            break;
          }
          movement -= remaining / speed;
          zombie.edge++;
          zombie.progress = 0;
          final nextStation = zombie.path[zombie.edge];
          if (placements.containsKey(nextStation)) {
            zombie.attackingTower = nextStation;
            zombie.towerAttackTimer = 0;
            break;
          }
        }
      }
      final arrived = zombies
          .where((z) => z.edge == z.path.length - 1 && z.attackingTower == null)
          .toList();
      if (arrived.any((z) => z.boss)) lives = 0;
      lives -= arrived.where((z) => !z.boss).length;
      zombies.removeWhere(
        (z) => z.edge == z.path.length - 1 && z.attackingTower == null,
      );
      _checkEndState();
    }
  }

  void _checkEndState() {
    if (status != 'playing') return;
    if (lives <= 0) {
      status = 'lost';
      message = '$targetLabel 방어에 실패했습니다.';
    } else if (activeZombieCount > zombieLimit) {
      status = 'lost';
      message = '감염체가 $zombieLimit마리를 넘어 작전이 실패했습니다.';
    } else if (bossDeadline != null &&
        elapsed >= bossDeadline! &&
        zombies.any((zombie) => zombie.boss)) {
      status = 'lost';
      message = '제한 시간 안에 보스를 처치하지 못했습니다.';
    } else if (bossesDefeated == bossSpawnTimes.length &&
        pendingBossRewards == 0 &&
        zombies.isEmpty) {
      status = 'won';
      message = '4회의 보스 공격을 모두 막아냈습니다.';
    }
  }
}
