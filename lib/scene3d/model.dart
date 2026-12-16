import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import '../battle.dart';
import '../daegu_map_geometry.dart';

/// Read-only projection of the active game, not a second simulation.
/// Coordinates are the same map units as stationAt and the Flame painter.
class SceneModel {
  SceneModel(this.region, this.geometry, this.battle);

  final String region;
  final DaeguMapGeometry geometry;
  final Battle battle;
  final _ids = Expando<int>();
  final _lanes = Expando<int>();
  int _nextId = 0;
  int _id(Zombie z) => _ids[z] ??= ++_nextId;

  late final List<String> _firstRoute = battle.origins.isEmpty
      ? const []
      : battle.pathFrom(battle.origins.first);

  late final String world = jsonEncode({
    'region': region,
    'shotDuration': BattleShot.duration,
    'meters': geometry.metersPerUnit,
    'width': DaeguMapGeometry.mapWidth,
    'height': DaeguMapGeometry.mapHeight,
    'target': battle.targetStationId,
    'origins': battle.origins,
    if (_firstRoute.length > 1)
      'primaryApproach': _firstRoute[_firstRoute.length - 2],
    'stations': [
      for (final s in geometry.stationPoints.entries)
        [
          s.key,
          battle.stationLabel(s.key),
          s.value.dx,
          s.value.dy,
          geometry.stationBearings[s.key] ?? 0,
          battle.graph[s.key]!.length,
        ],
    ],
    'routes': [
      for (final line in geometry.routePaths.entries)
        for (final type in line.value.entries)
          for (final section in type.value.computeMetrics())
            if (section.length > 0) [line.key, type.key, _points(section)],
    ],
  });

  // Non-Daegu edges are straight; retain bends in the existing OSM paths.
  List<double> _points(PathMetric metric) {
    final steps = geometry.hasTileAtlas ? (metric.length / .6).ceil() : 1;
    final points = <double>[];
    for (var i = 0; i <= steps; i++) {
      final p = metric.getTangentForOffset(metric.length * i / steps)!.position;
      points
        ..add(p.dx)
        ..add(p.dy);
    }
    return points;
  }

  ({Offset position, double yaw}) pose(Zombie z) {
    if (z.path.length < 2) {
      return (position: geometry.stationPoints[z.path.first]!, yaw: 0);
    }
    final attack = z.attackingTower != null;
    final edge = (z.edge - (attack && z.edge > 0 ? 1 : 0)).clamp(
      0,
      z.path.length - 2,
    );
    final from = z.path[edge], to = z.path[edge + 1];
    final distance = battle.distance(from, to);
    final end = z.edge >= z.path.length - 1 || (attack && z.edge > 0);
    final t = end
        ? 1.0
        : distance == 0
        ? 0.0
        : (z.progress / distance).clamp(0.0, 1.0).toDouble();
    final delta =
        geometry.pointAlongConnection(from, to, t + .015) -
        geometry.pointAlongConnection(from, to, t - .015);
    return (
      position: attack
          ? geometry.stationPoints[z.attackingTower!]!
          : geometry.pointAlongConnection(from, to, t),
      yaw: math.atan2(delta.dx, delta.dy),
    );
  }

  List<Object> _unit(Zombie z, int lane, {String? fieldStation}) {
    final p = pose(z);
    return [
      _id(z),
      z.kind.index,
      p.position.dx,
      p.position.dy,
      p.yaw,
      z.attackingTower == null
          ? -1.0
          : z.towerAttackTimer / Battle.towerAttackInterval,
      (z.hp / z.maxHp).clamp(0.0, 1.0),
      lane,
      z.attackingTower ?? '',
      if (fieldStation != null &&
          z.attackingTower == null &&
          z.edge + 1 < z.path.length &&
          (z.path[z.edge] == fieldStation ||
              z.path[z.edge + 1] == fieldStation))
        _approachEdge(z),
    ];
  }

  // Optional draw-only metadata. Keep the normal tactical coordinates,
  // authoritative target ID, and hit payload identical. Hidden crawlers
  // are still filtered out before any following road art can see them.
  List<Object> _approachEdge(Zombie z) {
    final from = z.path[z.edge], to = z.path[z.edge + 1];
    final length = battle.distance(from, to) * 1000;
    return [from, to, (length - z.progress * 1000).clamp(0.0, length), length];
  }

  String frame(
    String selected, {
    required bool paused,
    List<double>? fieldCamera,
  }) {
    final fieldStation = fieldCamera == null ? null : selected;
    final units = <List<Object>>[];
    final attackers = <String, int>{};
    for (final z in battle.zombies) {
      if (z.hp <= 0 || battle.isHidden(z)) continue;
      final station = z.attackingTower;
      final lane = station == null
          ? 0
          : attackers.update(station, (n) => n + 1, ifAbsent: () => 0);
      _lanes[z] = lane;
      units.add(_unit(z, lane, fieldStation: fieldStation));
    }
    // A lethal hit removes its target from zombies before the next frame.
    // Keep just the final pose for the lifetime of the real visual event.
    final defeated = <Zombie>{
      for (final s in battle.shots)
        if (s.target.hp <= 0 && !battle.isHidden(s.target)) s.target,
    };
    return jsonEncode({
      'clock': battle.elapsed,
      'paused': paused,
      'selected': selected,
      if (fieldCamera != null) 'field': fieldCamera,
      'units': units,
      if (defeated.isNotEmpty)
        'defeated': [
          for (final z in defeated)
            _unit(z, _lanes[z] ?? 0, fieldStation: fieldStation),
        ],
      'towers': [
        for (final t in battle.placements.entries)
          [
            t.key,
            t.value,
            (battle.towerHealth[t.key] ?? Battle.towerMaxHealth) /
                Battle.towerMaxHealth,
            battle.towerLevels[t.value] ?? 1,
          ],
      ],
      'shots': [
        for (final s in battle.shots)
          if (!battle.isHidden(s.target))
            [s.station, _id(s.target), s.progress, s.tower],
      ],
    });
  }
}
