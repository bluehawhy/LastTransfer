import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Offset;

/// All layers share the Web Mercator origin of the exported OSM background.
class DaeguMapGeometry {
  DaeguMapGeometry._(this.stationPoints, this.routePaths, this.network, this._edges);
  static const mapWidth = 1672.0;
  static const mapHeight = mapWidth * 22528 / 40960;
  static const sourcePixelsPerUnit = 40960 / mapWidth;
  static const lineNames = ['1호선', '2호선', '3호선'];
  final Map<String, Offset> stationPoints;
  final Map<String, ui.Path> routePaths;
  final Map<String, dynamic> network;
  final Map<String, _EdgeSegment> _edges;

  static Offset project(double longitude, double latitude) {
    final radians = latitude * math.pi / 180;
    final mercator = math.log(math.tan(math.pi / 4 + radians / 2));
    return Offset(
      (((longitude + 180) / 360 * 16384) - 14036) * 2048 / sourcePixelsPerUnit,
      (((1 - mercator / math.pi) / 2 * 16384) - 6435) * 2048 / sourcePixelsPerUnit,
    );
  }

  factory DaeguMapGeometry.fromNetwork(
    Map<String, dynamic> network, {
    Map<String, dynamic>? railGeometry,
  }) {
    final stations = network['stations'] as Map<String, dynamic>;
    final points = <String, Offset>{
      for (final entry in stations.entries)
        entry.key: project(
          (entry.value['lon'] as num).toDouble(),
          (entry.value['lat'] as num).toDouble(),
        ),
    };
    final shapes = <String, List>{};
    if (railGeometry != null) {
      for (final shape in railGeometry['edges'] as List) {
        final pair = shape['stations'] as List;
        shapes['${pair[0]}|${pair[1]}'] = shape['points'] as List;
      }
    }
    final routes = {for (final line in lineNames) line: ui.Path()};
    final segments = <String, _EdgeSegment>{};
    for (final edge in network['connections'] as List) {
      final pair = (edge['stations'] as List).cast<String>();
      final from = pair[0];
      final to = pair[1];
      var shape = shapes['$from|$to'];
      shape ??= shapes['$to|$from']?.reversed.toList();
      if (railGeometry != null && shape == null) {
        throw FormatException('Missing OSM rail geometry: $from–$to');
      }
      final path = ui.Path()..moveTo(points[from]!.dx, points[from]!.dy);
      if (shape != null) {
        for (final vertex in shape.skip(1).take(shape.length - 2)) {
          path.lineTo(
            (vertex[0] as num).toDouble() / sourcePixelsPerUnit,
            (vertex[1] as num).toDouble() / sourcePixelsPerUnit,
          );
        }
      }
      path.lineTo(points[to]!.dx, points[to]!.dy);
      final lines = (edge['lines'] as List).cast<String>();
      for (final line in lines) { routes[line]!.addPath(path, Offset.zero); }
      segments[_key(from, to)] = _EdgeSegment(from, lines.first, path.computeMetrics().single);
    }
    return DaeguMapGeometry._(
      Map.unmodifiable(points), Map.unmodifiable(routes), network, segments,
    );
  }

  String? lineForConnection(String from, String to) => _edges[_key(from, to)]?.line;

  Offset pointAlongConnection(String from, String to, double progress) {
    final edge = _edges[_key(from, to)];
    if (edge == null) throw ArgumentError('No connection: $from–$to');
    final t = progress.clamp(0.0, 1.0).toDouble();
    if (t == 0) return stationPoints[from]!;
    if (t == 1) return stationPoints[to]!;
    final directed = from == edge.from ? t : 1 - t;
    return edge.metric.getTangentForOffset(edge.metric.length * directed)!.position;
  }

  String? nearestStation(Offset point, {required double radius}) {
    String? nearest;
    var distance = radius;
    for (final entry in stationPoints.entries) {
      final next = (entry.value - point).distance;
      if (next <= distance) { nearest = entry.key; distance = next; }
    }
    return nearest;
  }

  bool shouldShowStationName(String station) => stationPoints.containsKey(station);
  static String _key(String a, String b) => a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';
}

class _EdgeSegment {
  const _EdgeSegment(this.from, this.line, this.metric);
  final String from;
  final String line;
  final ui.PathMetric metric;
}
