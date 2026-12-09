import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Offset;

/// Screen-space rail geometry. The game network remains the source of station
/// and connection data; these hand-routed paths follow the visible arterials.
class DaeguMapGeometry {
  DaeguMapGeometry._({
    required this.stationPoints,
    required this.routePaths,
    required this.network,
    required Map<String, _EdgeSegment> edgeSegments,
  }) : _edgeSegments = edgeSegments;

  static const mapWidth = 1672.0;
  static const mapHeight = 941.0;
  static const lineNames = <String>['1호선', '2호선', '3호선'];

  final Map<String, Offset> stationPoints;
  final Map<String, ui.Path> routePaths;
  final Map<String, dynamic> network;
  final Map<String, _EdgeSegment> _edgeSegments;

  factory DaeguMapGeometry.fromNetwork(Map<String, dynamic> network) {
    final stations = network['stations'] as Map<String, dynamic>;
    final connections = network['connections'] as List;
    final railRoutes = _railRoutes();
    final routePaths = <String, ui.Path>{};
    final edgeSegments = <String, _EdgeSegment>{};
    final stationPoints = <String, Offset>{};
    final stationOffsets = <String, double>{};
    final connectionLines = <String, Set<String>>{};

    for (final edge in connections) {
      final pair = edge['stations'] as List;
      final key = _edgeKey(pair[0] as String, pair[1] as String);
      connectionLines.putIfAbsent(key, () => <String>{}).addAll(
        (edge['lines'] as List).cast<String>(),
      );
    }

    for (final line in lineNames) {
      final nodes = <_StationNode>[];
      for (final entry in stations.entries) {
        final value = entry.value as Map<String, dynamic>;
        if (!(value['lines'] as List).contains(line)) continue;
        final ids = value['official_ids'] as Map<String, dynamic>;
        final id = int.tryParse(ids[line]?.toString() ?? '');
        if (id == null) {
          throw FormatException('Missing official station id for ${entry.key} on $line');
        }
        nodes.add(_StationNode(entry.key, id));
      }
      nodes.sort((a, b) => a.officialId.compareTo(b.officialId));
      if (nodes.length < 2) {
        throw FormatException('Expected at least two stations on $line');
      }

      final rail = railRoutes[line]!;
      final metrics = rail.path.computeMetrics().toList();
      if (metrics.length != 1) {
        throw FormatException('Expected one continuous route path for $line');
      }
      final metric = metrics.single;
      routePaths[line] = rail.path;

      final anchors = <int, double>{};
      for (final entry in rail.anchors.entries) {
        final nodeIndex = nodes.indexWhere(
          (node) => node.officialId == entry.key,
        );
        if (nodeIndex < 0) {
          throw FormatException('Missing route anchor ${entry.key} on $line');
        }
        anchors[entry.key] = _offsetForPoint(metric, entry.value);
      }
      final anchorIds = anchors.keys.toList()..sort();
      if (anchorIds.first != nodes.first.officialId ||
          anchorIds.last != nodes.last.officialId) {
        throw FormatException('Route anchors must include both ends of $line');
      }

      for (var anchorIndex = 0; anchorIndex < anchorIds.length - 1; anchorIndex++) {
        final startId = anchorIds[anchorIndex];
        final endId = anchorIds[anchorIndex + 1];
        final startIndex = nodes.indexWhere((node) => node.officialId == startId);
        final endIndex = nodes.indexWhere((node) => node.officialId == endId);
        if (endIndex <= startIndex) {
          throw FormatException('Invalid route anchor order on $line');
        }

        var totalKm = 0.0;
        for (var i = startIndex; i < endIndex; i++) {
          totalKm += _edgeKeyedDistanceKm(stations, nodes[i].name, nodes[i + 1].name);
        }
        var traversedKm = 0.0;
        for (var i = startIndex; i <= endIndex; i++) {
          final node = nodes[i];
          final pathOffset = i == startIndex
              ? anchors[startId]!
              : i == endIndex
                  ? anchors[endId]!
                  : anchors[startId]! +
                      (anchors[endId]! - anchors[startId]!) *
                          (traversedKm / totalKm);
          final point = i == startIndex
              ? rail.anchors[startId]!
              : i == endIndex
                  ? rail.anchors[endId]!
                  : _pointAt(metric, pathOffset);
          stationOffsets[node.name] = pathOffset;
          stationPoints[node.name] = point;
          if (i < endIndex) {
            traversedKm += _edgeKeyedDistanceKm(
              stations,
              nodes[i].name,
              nodes[i + 1].name,
            );
          }
        }
      }

      for (var i = 0; i < nodes.length - 1; i++) {
        final from = nodes[i].name;
        final to = nodes[i + 1].name;
        final pairKey = _edgeKey(from, to);
        if (!(connectionLines[pairKey]?.contains(line) ?? false)) {
          throw FormatException(
            'Adjacent stations $from and $to are not connected on $line',
          );
        }
        final segmentPath = metric.extractPath(
          stationOffsets[from]!,
          stationOffsets[to]!,
        );
        final segmentMetrics = segmentPath.computeMetrics().toList();
        if (segmentMetrics.length != 1 || segmentMetrics.single.length <= 0) {
          throw FormatException('Could not build route segment on $line');
        }
        edgeSegments[pairKey] = _EdgeSegment(
          line: line,
          forwardFrom: from,
          forwardTo: to,
          metric: segmentMetrics.single,
        );
      }
    }

    if (edgeSegments.length != connections.length) {
      throw FormatException(
        'Mapped ${edgeSegments.length} route edges for ${connections.length} connections',
      );
    }
    return DaeguMapGeometry._(
      stationPoints: Map.unmodifiable(stationPoints),
      routePaths: Map.unmodifiable(routePaths),
      network: network,
      edgeSegments: Map.unmodifiable(edgeSegments),
    );
  }

  String? lineForConnection(String from, String to) =>
      _edgeSegments[_edgeKey(from, to)]?.line;

  Offset pointAlongConnection(String from, String to, double progress) {
    final segment = _edgeSegments[_edgeKey(from, to)];
    if (segment == null) {
      throw ArgumentError('No route connection between $from and $to');
    }
    final t = progress.clamp(0.0, 1.0).toDouble();
    if (t == 0) return stationPoints[from]!;
    if (t == 1) return stationPoints[to]!;
    final directedT = from == segment.forwardFrom ? t : 1 - t;
    final tangent = segment.metric.getTangentForOffset(
      segment.metric.length * directedT,
    );
    if (tangent == null) {
      throw StateError('Could not sample route segment between $from and $to');
    }
    return tangent.position;
  }

  String? nearestStation(Offset point, {required double radius}) {
    String? nearest;
    var nearestDistance = radius;
    for (final entry in stationPoints.entries) {
      final distance = (entry.value - point).distance;
      if (distance <= nearestDistance) {
        nearest = entry.key;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  bool shouldShowStationName(
    String station, {
    required double zoom,
    bool selected = false,
    bool towerPlaced = false,
  }) {
    if (selected || towerPlaced) return true;
    final value = network['stations'][station] as Map<String, dynamic>;
    final lines = value['lines'] as List;
    return lines.length > 1 || value['degree'] == 1;
  }

  static Map<String, _RailRoute> _railRoutes() => {
    '1호선': _RailRoute(
      path: ui.Path()
        ..moveTo(0, 930)
        ..cubicTo(55, 917, 105, 875, 143, 843)
        ..cubicTo(211, 796, 244, 751, 301, 736)
        ..cubicTo(358, 721, 395, 719, 431, 684)
        ..cubicTo(467, 649, 477, 624, 527, 590)
        ..cubicTo(577, 556, 638, 579, 709, 580)
        ..cubicTo(737, 550, 751, 489, 782, 451)
        ..cubicTo(813, 396, 867, 365, 936, 348)
        ..cubicTo(1005, 331, 1040, 315, 1107, 297)
        ..cubicTo(1174, 279, 1249, 284, 1384, 189)
        ..cubicTo(1465, 130, 1550, 70, 1672, 25),
      anchors: {
        115: const Offset(0, 930),
        123: const Offset(143, 843),
        129: const Offset(709, 580),
        130: const Offset(782, 451),
        131: const Offset(936, 348),
        132: const Offset(1107, 297),
        135: const Offset(1384, 189),
        149: const Offset(1672, 25),
      },
    ),
    '2호선': _RailRoute(
      path: ui.Path()
        ..moveTo(65, 378)
        ..cubicTo(145, 407, 209, 377, 278, 385)
        ..cubicTo(347, 393, 393, 424, 461, 445)
        ..cubicTo(484, 446, 507, 444, 532, 445)
        ..cubicTo(570, 446, 607, 450, 645, 454)
        ..cubicTo(700, 458, 740, 441, 782, 451)
        ..cubicTo(841, 461, 910, 473, 1033, 471)
        ..cubicTo(1156, 469, 1113, 466, 1155, 464)
        ..cubicTo(1230, 448, 1283, 457, 1313, 479)
        ..cubicTo(1343, 501, 1369, 520, 1447, 521)
        ..cubicTo(1525, 522, 1532, 504, 1582, 508),
      anchors: {
        216: const Offset(65, 378),
        229: const Offset(532, 445),
        230: const Offset(782, 451),
        233: const Offset(1155, 464),
        244: const Offset(1582, 508),
      },
    ),
    '3호선': _RailRoute(
      path: ui.Path()
        ..moveTo(247, 104)
        ..cubicTo(272, 128, 299, 153, 327, 174)
        ..cubicTo(323, 195, 331, 210, 352, 227)
        ..cubicTo(373, 244, 399, 242, 435, 270)
        ..cubicTo(471, 298, 462, 289, 477, 300)
        ..cubicTo(503, 321, 523, 345, 519, 375)
        ..cubicTo(515, 405, 519, 421, 532, 445)
        ..cubicTo(550, 480, 584, 502, 612, 518)
        ..cubicTo(640, 534, 681, 554, 709, 580)
        ..cubicTo(773, 600, 783, 620, 819, 648)
        ..cubicTo(855, 676, 917, 687, 965, 705)
        ..cubicTo(1013, 723, 1102, 705, 1146, 718)
        ..cubicTo(1190, 731, 1205, 706, 1201, 717)
        ..cubicTo(1197, 728, 1276, 732, 1284, 738)
        ..cubicTo(1292, 744, 1384, 797, 1415, 794)
        ..cubicTo(1446, 791, 1468, 821, 1486, 837),
      anchors: {
        312: const Offset(247, 104),
        328: const Offset(477, 300),
        329: const Offset(532, 445),
        331: const Offset(709, 580),
        338: const Offset(1201, 717),
        341: const Offset(1486, 837),
      },
    ),
  };

  static double _offsetForPoint(ui.PathMetric metric, Offset target) {
    var nearestOffset = 0.0;
    var nearestDistance = double.infinity;
    for (var offset = 0.0; offset <= metric.length; offset += .5) {
      final tangent = metric.getTangentForOffset(offset);
      if (tangent == null) continue;
      final distance = (tangent.position - target).distance;
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestOffset = offset;
      }
    }
    return nearestOffset;
  }

  static Offset _pointAt(ui.PathMetric metric, double offset) =>
      metric.getTangentForOffset(offset)?.position ??
      const Offset(mapWidth / 2, mapHeight / 2);

  static double _edgeKeyedDistanceKm(
    Map<String, dynamic> stations,
    String a,
    String b,
  ) {
    final first = stations[a] as Map<String, dynamic>;
    final second = stations[b] as Map<String, dynamic>;
    final lat1 = (first['lat'] as num).toDouble() * math.pi / 180;
    final lat2 = (second['lat'] as num).toDouble() * math.pi / 180;
    final deltaLat = lat2 - lat1;
    final deltaLon =
        ((second['lon'] as num).toDouble() -
            (first['lon'] as num).toDouble()) *
        math.pi /
        180;
    final haversine =
        math.pow(math.sin(deltaLat / 2), 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.pow(math.sin(deltaLon / 2), 2);
    return 12742 * math.asin(math.sqrt(haversine));
  }

  static String _edgeKey(String a, String b) =>
      a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';
}

class _StationNode {
  const _StationNode(this.name, this.officialId);

  final String name;
  final int officialId;
}

class _RailRoute {
  const _RailRoute({required this.path, required this.anchors});

  final ui.Path path;
  final Map<int, Offset> anchors;
}

class _EdgeSegment {
  const _EdgeSegment({
    required this.line,
    required this.forwardFrom,
    required this.forwardTo,
    required this.metric,
  });

  final String line;
  final String forwardFrom;
  final String forwardTo;
  final ui.PathMetric metric;
}
