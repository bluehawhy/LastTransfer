import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Offset;

/// Shared screen-space geometry for the Daegu game map.
///
/// The displayed rail lines and the zombie movement paths are built from the
/// same 91-station network so markers, towers, and movement cannot drift apart.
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
    final bounds = network['bounds'] as List;
    final routePaths = <String, ui.Path>{};
    final edgeSegments = <String, _EdgeSegment>{};
    final connectionLines = <String, Set<String>>{};

    for (final edge in connections) {
      final pair = edge['stations'] as List;
      final key = _edgeKey(pair[0] as String, pair[1] as String);
      connectionLines.putIfAbsent(key, () => <String>{}).addAll(
        (edge['lines'] as List).cast<String>(),
      );
    }

    final mercatorBounds = _projectBounds(bounds);
    final lineStations = <String, List<_StationNode>>{};

    for (final line in lineNames) {
      final nodes = <_StationNode>[];
      for (final entry in stations.entries) {
        final value = entry.value as Map<String, dynamic>;
        final lines = (value['lines'] as List).cast<String>();
        if (!lines.contains(line)) continue;
        final ids = value['official_ids'] as Map<String, dynamic>;
        final id = int.tryParse(ids[line]?.toString() ?? '');
        if (id == null) {
          throw FormatException('Missing official station id for ${entry.key} on $line');
        }
        final projected = _projectStation(
          value['lon'] as num,
          value['lat'] as num,
          mercatorBounds,
        );
        nodes.add(_StationNode(entry.key, id, projected));
      }
      nodes.sort((a, b) => a.officialId.compareTo(b.officialId));
      if (nodes.length < 2) {
        throw FormatException('Expected at least two stations on $line');
      }
      lineStations[line] = nodes;

      final fullPath = ui.Path()..moveTo(nodes.first.point.dx, nodes.first.point.dy);
      for (var i = 0; i < nodes.length - 1; i++) {
        final controls = _curveControls(nodes, i);
        fullPath.cubicTo(
          controls.$1.dx,
          controls.$1.dy,
          controls.$2.dx,
          controls.$2.dy,
          nodes[i + 1].point.dx,
          nodes[i + 1].point.dy,
        );

        final pairKey = _edgeKey(nodes[i].name, nodes[i + 1].name);
        if (!(connectionLines[pairKey]?.contains(line) ?? false)) {
          throw FormatException(
            'Adjacent stations ${nodes[i].name} and ${nodes[i + 1].name} '
            'are not connected on $line',
          );
        }
        final segmentPath = ui.Path()
          ..moveTo(nodes[i].point.dx, nodes[i].point.dy)
          ..cubicTo(
            controls.$1.dx,
            controls.$1.dy,
            controls.$2.dx,
            controls.$2.dy,
            nodes[i + 1].point.dx,
            nodes[i + 1].point.dy,
          );
        final metrics = segmentPath.computeMetrics().toList();
        if (metrics.length != 1 || metrics.single.length <= 0) {
          throw FormatException('Could not build route segment on $line');
        }
        edgeSegments[pairKey] = _EdgeSegment(
          line: line,
          forwardFrom: nodes[i].name,
          forwardTo: nodes[i + 1].name,
          metric: metrics.single,
        );
      }
      routePaths[line] = fullPath;
    }

    if (edgeSegments.length != connections.length) {
      throw FormatException(
        'Mapped ${edgeSegments.length} route edges for ${connections.length} connections',
      );
    }

    return DaeguMapGeometry._(
      stationPoints: Map.unmodifiable({
        for (final entry in lineStations.entries)
          for (final node in entry.value)
            node.name: node.point,
      }),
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
    if (selected || towerPlaced || zoom >= 2) return true;
    final value = network['stations'][station] as Map<String, dynamic>;
    final lines = value['lines'] as List;
    return lines.length > 1 || value['degree'] == 1;
  }

  static String _edgeKey(String a, String b) =>
      a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';

  static double _number(dynamic value) => (value as num).toDouble();

  static double _distanceKm(Map<String, dynamic> stations, String a, String b) {
    final first = stations[a] as Map<String, dynamic>;
    final second = stations[b] as Map<String, dynamic>;
    final lat1 = _number(first['lat']) * math.pi / 180;
    final lat2 = _number(second['lat']) * math.pi / 180;
    final deltaLat = lat2 - lat1;
    final deltaLon = (_number(second['lon']) - _number(first['lon'])) *
        math.pi /
        180;
    final haversine = math.pow(math.sin(deltaLat / 2), 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.pow(math.sin(deltaLon / 2), 2);
    return 12742 * math.asin(math.sqrt(haversine));
  }

  static List<double> _projectBounds(List bounds) {
    List<double> mercator(double lon, double lat) => [
      (lon + 180) / 360,
      (1 -
              math.log(
                    math.tan(lat * math.pi / 180) +
                        1 / math.cos(lat * math.pi / 180),
                  ) /
                  math.pi) /
          2,
    ];
    final topLeft = mercator(
      _number(bounds[0]),
      _number(bounds[3]),
    );
    final bottomRight = mercator(
      _number(bounds[2]),
      _number(bounds[1]),
    );
    return [
      topLeft[0],
      topLeft[1],
      bottomRight[0],
      bottomRight[1],
    ];
  }

  static Offset _projectStation(
    num longitude,
    num latitude,
    List<double> bounds,
  ) {
    final lon = _number(longitude);
    final lat = _number(latitude);
    final x = (lon + 180) / 360;
    final y = (1 -
            math.log(
                  math.tan(lat * math.pi / 180) +
                      1 / math.cos(lat * math.pi / 180),
                ) /
                math.pi) /
        2;
    final width = bounds[2] - bounds[0];
    final height = bounds[3] - bounds[1];
    final scale = math.min(mapWidth / width, mapHeight / height);
    final offsetX = (mapWidth - width * scale) / 2;
    final offsetY = (mapHeight - height * scale) / 2;
    return Offset(
      offsetX + (x - bounds[0]) * scale,
      offsetY + (y - bounds[1]) * scale,
    );
  }

  static (Offset, Offset) _curveControls(List<_StationNode> nodes, int index) {
    final previous = index == 0 ? nodes[index].point : nodes[index - 1].point;
    final start = nodes[index].point;
    final end = nodes[index + 1].point;
    final next = index + 2 == nodes.length
        ? nodes[index + 1].point
        : nodes[index + 2].point;
    return (
      start + (end - previous) / 6,
      end - (next - start) / 6,
    );
  }
}

class _StationNode {
  const _StationNode(this.name, this.officialId, this.point);

  final String name;
  final int officialId;
  final Offset point;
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
