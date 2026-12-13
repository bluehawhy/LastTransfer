import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Offset;

/// Station drawing, hit detection and movement use one projection per map.
class DaeguMapGeometry {
  DaeguMapGeometry._(
    this.stationPoints,
    this.routePaths,
    this.stationTrackTypes,
    this.stationBearings,
    this.network,
    this._edges,
    this.metersPerUnit,
    this.hasTileAtlas,
  );
  static const mapWidth = 1672.0;
  static const mapHeight = mapWidth * 22528 / 40960;
  static const sourcePixelsPerUnit = 40960 / mapWidth;
  final double metersPerUnit;
  final bool hasTileAtlas;
  double get widthMeters => mapWidth * metersPerUnit;
  final Map<String, Offset> stationPoints;

  /// Rail geometry split by line and track elevation so underground stretches
  /// can be drawn translucently above the unchanged map artwork.
  final Map<String, Map<String, ui.Path>> routePaths;
  final Map<String, String> stationTrackTypes;
  final Map<String, double> stationBearings;
  final Map<String, dynamic> network;
  final Map<String, _EdgeSegment> _edges;

  static Offset project(double longitude, double latitude) {
    final radians = latitude * math.pi / 180;
    final mercator = math.log(math.tan(math.pi / 4 + radians / 2));
    return Offset(
      (((longitude + 180) / 360 * 16384) - 14036) * 2048 / sourcePixelsPerUnit,
      (((1 - mercator / math.pi) / 2 * 16384) - 6435) *
          2048 /
          sourcePixelsPerUnit,
    );
  }

  factory DaeguMapGeometry.fromNetwork(
    Map<String, dynamic> network, {
    Map<String, dynamic>? railGeometry,
  }) {
    final stations = network['stations'] as Map<String, dynamic>;
    final hasTileAtlas = railGeometry != null ||
        network['city'] == '대구권' ||
        network['city'] == '대구';
    // Daegu is registered to the existing Web Mercator tile export. Fit
    // other regions to the outermost stations, preserving local distances.
    var metersPerUnit = sourcePixelsPerUnit * .967699190398124;
    Offset Function(double, double) stationPosition = project;
    if (!hasTileAtlas) {
      final lons = stations.values.map((s) => (s['lon'] as num).toDouble());
      final lats = stations.values.map((s) => (s['lat'] as num).toDouble());
      final west = lons.reduce(math.min);
      final east = lons.reduce(math.max);
      final south = lats.reduce(math.min);
      final north = lats.reduce(math.max);
      final centerLon = (west + east) / 2;
      final centerLat = (north + south) / 2;
      final lonMeters = 111320 * math.cos(centerLat * math.pi / 180);
      metersPerUnit = math.max(
        1.0,
        math.max(
          (east - west) * lonMeters / (mapWidth * .90),
          (north - south) * 111320 / (mapHeight * .84),
        ),
      );
      stationPosition = (lon, lat) => Offset(
        mapWidth / 2 + (lon - centerLon) * lonMeters / metersPerUnit,
        mapHeight / 2 - (lat - centerLat) * 111320 / metersPerUnit,
      );
    }
    final points = <String, Offset>{
      for (final entry in stations.entries)
        entry.key: stationPosition(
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
    const trackTypes = ['underground', 'surface', 'elevated', 'unknown'];
    final lineNames = <String>{
      for (final edge in network['connections'] as List)
        ...(edge['lines'] as List).cast<String>(),
    };
    final routes = {
      for (final line in lineNames)
        line: {for (final type in trackTypes) type: ui.Path()},
    };
    final stationTypes = <String, String>{};
    final stationTypeRanks = <String, int>{};
    final stationBearings = <String, double>{};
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
      final metric = path.computeMetrics().single;
      final lines = (edge['lines'] as List).cast<String>();
      final profiles = edge['track_profile'] as Map? ?? const {};
      for (final line in lines) {
        final profile = profiles[line] as Map?;
        final type = profile?['type'] as String? ?? 'unknown';
        final profileSections = profile?['game_sections'] as List?;
        final sections = type == 'mixed' && profileSections != null
            ? profileSections
            : [
                {'type': type, 'fraction': 1.0},
              ];
        var startFraction = 0.0;
        for (var index = 0; index < sections.length; index++) {
          final section = sections[index] as Map;
          final sectionType = section['type'] as String? ?? 'unknown';
          final fraction =
              (section['fraction'] as num?)?.toDouble() ??
              (index == sections.length - 1 ? 1 - startFraction : 0);
          final endFraction = index == sections.length - 1
              ? 1.0
              : (startFraction + fraction).clamp(startFraction, 1.0).toDouble();
          if (endFraction > startFraction) {
            final sectionPath = type == 'mixed'
                ? _metricSection(metric, startFraction, endFraction)
                : path;
            (routes[line]![sectionType] ?? routes[line]!['unknown']!).addPath(
              sectionPath,
              Offset.zero,
            );
          }
          if (index == 0) {
            _setStationType(stationTypes, stationTypeRanks, from, sectionType);
            _setStationBearing(
              stationBearings,
              stationTypeRanks,
              from,
              sectionType,
              metric,
              startFraction,
            );
          }
          if (index == sections.length - 1) {
            _setStationType(stationTypes, stationTypeRanks, to, sectionType);
            _setStationBearing(
              stationBearings,
              stationTypeRanks,
              to,
              sectionType,
              metric,
              endFraction,
            );
          }
          startFraction = endFraction;
        }
      }
      segments[_key(from, to)] = _EdgeSegment(from, lines.first, metric);
    }
    return DaeguMapGeometry._(
      Map.unmodifiable(points),
      Map.unmodifiable({
        for (final entry in routes.entries)
          entry.key: Map<String, ui.Path>.unmodifiable(entry.value),
      }),
      Map.unmodifiable(stationTypes),
      Map.unmodifiable(stationBearings),
      network,
      segments,
      metersPerUnit,
      hasTileAtlas,
    );
  }

  static int _trackTypeRank(String type) => switch (type) {
    'elevated' => 3,
    'surface' => 2,
    'underground' => 1,
    _ => 0,
  };

  static void _setStationType(
    Map<String, String> types,
    Map<String, int> ranks,
    String station,
    String type,
  ) {
    final rank = _trackTypeRank(type);
    if (rank >= (ranks[station] ?? -1)) {
      types[station] = type;
      ranks[station] = rank;
    }
  }

  static void _setStationBearing(
    Map<String, double> bearings,
    Map<String, int> ranks,
    String station,
    String type,
    ui.PathMetric metric,
    double fraction,
  ) {
    if ((ranks[station] ?? -1) > _trackTypeRank(type)) return;
    final tangent = metric.getTangentForOffset(metric.length * fraction);
    if (tangent != null) {
      bearings[station] = math.atan2(tangent.vector.dy, tangent.vector.dx);
    }
  }

  static ui.Path _metricSection(
    ui.PathMetric metric,
    double startFraction,
    double endFraction,
  ) {
    final start = metric.length * startFraction;
    final end = metric.length * endFraction;
    final steps = math.max(1, ((end - start) / 3).ceil());
    Offset point(double distance) => metric
        .getTangentForOffset(distance.clamp(0.0, metric.length).toDouble())!
        .position;
    final result = ui.Path()..moveTo(point(start).dx, point(start).dy);
    for (var step = 1; step <= steps; step++) {
      final sample = point(start + (end - start) * step / steps);
      result.lineTo(sample.dx, sample.dy);
    }
    return result;
  }

  String? lineForConnection(String from, String to) =>
      _edges[_key(from, to)]?.line;

  Offset pointAlongConnection(String from, String to, double progress) {
    final edge = _edges[_key(from, to)];
    if (edge == null) throw ArgumentError('No connection: $from–$to');
    final t = progress.clamp(0.0, 1.0).toDouble();
    if (t == 0) return stationPoints[from]!;
    if (t == 1) return stationPoints[to]!;
    final directed = from == edge.from ? t : 1 - t;
    return edge.metric
        .getTangentForOffset(edge.metric.length * directed)!
        .position;
  }

  String? nearestStation(Offset point, {required double radius}) {
    String? nearest;
    var distance = radius;
    for (final entry in stationPoints.entries) {
      final next = (entry.value - point).distance;
      if (next <= distance) {
        nearest = entry.key;
        distance = next;
      }
    }
    return nearest;
  }

  bool shouldShowStationName(String station) =>
      stationPoints.containsKey(station);
  static String _key(String a, String b) =>
      a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';
}

class _EdgeSegment {
  const _EdgeSegment(this.from, this.line, this.metric);
  final String from;
  final String line;
  final ui.PathMetric metric;
}
