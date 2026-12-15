import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';

import 'gzip_native.dart' if (dart.library.js_interop) 'gzip_web.dart';

const _overviewRoot = 'assets/maps/surface';
const _detailRoot = 'web/scene3d/osm';

Future<Map> _loadPack(String path) async {
  final raw = await rootBundle.load(path);
  final bytes = raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes);
  final data = bytes.length >= 2 && bytes[0] == 31 && bytes[1] == 139
      ? await inflate(bytes)
      : bytes;
  return jsonDecode(utf8.decode(data)) as Map;
}

/// Real geography is a shared optional background; gameplay never needs it.
class RegionSurface {
  RegionSurface._(
    this.region,
    this.meters,
    this._major,
    this._water,
    this._streams,
    this._tileSize,
    this._embedded,
  );

  static Future<RegionSurface?> load(
    String region,
    double metersPerUnit,
  ) async {
    try {
      final map = await _loadPack('$_overviewRoot/$region.json.gz');
      final atlas = RegionSurface.decode(region, map);
      return (atlas.meters / metersPerUnit - 1).abs() < .00001 ? atlas : null;
    } catch (_) {
      return null;
    }
  }

  factory RegionSurface.decode(String region, Map map) {
    if (map['version'] != 1) {
      throw const FormatException('Invalid map overview');
    }
    final meters = (map['meters'] as num).toDouble(), unit = 1 / meters;
    if (!meters.isFinite || meters <= 0) {
      throw const FormatException('Invalid map projection');
    }

    final water = Path()..fillType = PathFillType.evenOdd;
    for (final polygon in map['water'] as List) {
      for (final ring in polygon as List) {
        _path(water, ring as List, 0, unit, 0, 0, close: true);
      }
    }
    final streams = <int, Path>{};
    for (final row in (map['streams'] as List).cast<List>()) {
      _path(streams.putIfAbsent(row[0] as int, Path.new), row, 1, unit, 0, 0);
    }
    final major = _roads(map['roads'] as List, unit, 0, 0);
    return RegionSurface._(
      region,
      meters,
      major,
      water,
      streams,
      (map['tile'] as num).toDouble(),
      (map['tiles'] as Map).cast<String, dynamic>(),
    );
  }

  final String region;
  final double meters, _tileSize;
  final Map<(int, int), Path> _major;
  final Path _water;
  final Map<int, Path> _streams;
  final Map<String, dynamic> _embedded;
  final _pending = <String>{}, _missing = <String>{};
  final _packs = <String, Map>{};
  final _cache = <String, _SurfaceTile>{};
  Map? _index;
  int _tileGeneration = 0;
  (int, int, int, int, int, int, int)? _window;
  List<_SurfaceTile> _windowTiles = const [];
  bool _started = false, _closed = false;

  void dispose() {
    _closed = true;
    _packs.clear();
    _cache.clear();
    _windowTiles = const [];
  }

  Future<void> _readIndex() async {
    try {
      final index = jsonDecode(
        await rootBundle.loadString('$_detailRoot/index.json'),
      ) as Map;
      final spec = (index['regions'] as Map)[region] as Map?;
      if (!_closed &&
          spec != null &&
          (index['tile'] as num) == _tileSize &&
          ((spec['meters'] as num) / meters - 1).abs() < .00001) {
        _index = spec;
        _tileGeneration++;
      }
    } catch (_) {
      // Overviews remain visible when a details pack isn't installed.
    }
  }

  Future<void> _readTilePack(String file) async {
    _pending.add(file);
    try {
      final pack = await _loadPack('$_detailRoot/$file');
      if (!_closed) {
        _packs[file] = pack;
        while (_packs.length > 4) {
          _packs.remove(_packs.keys.first);
        }
      }
    } catch (_) {
      _missing.add(file);
    } finally {
      _pending.remove(file);
      _tileGeneration++;
    }
  }

  List<_SurfaceTile> _visibleTiles(Rect view) {
    if (_closed) return const [];
    if (_embedded.isEmpty && !_started) {
      _started = true;
      unawaited(_readIndex());
    }
    final spec = _index;
    final chunks = spec?['chunks'] as Map?;
    final files = spec?['files'] as List?;
    final unit = _tileSize / meters;
    final frame = view.inflate(165 / meters);
    final xmin = (frame.left / unit).floor(),
        xmax = (frame.right / unit).floor();
    final ymin = (frame.top / unit).floor(),
        ymax = (frame.bottom / unit).floor();
    final window = (
      xmin,
      xmax,
      ymin,
      ymax,
      (view.center.dx / unit).floor(),
      (view.center.dy / unit).floor(),
      _tileGeneration,
    );
    if (_window == window) return _windowTiles;
    _window = window;
    final candidates = <(int, int)>[];
    for (var x = xmin; x <= xmax; x++) {
      for (var y = ymin; y <= ymax; y++) {
        final k = '$x,$y';
        if (_embedded.containsKey(k) || chunks?.containsKey(k) == true) {
          candidates.add((x, y));
        }
      }
    }
    double distance((int, int) tile) =>
        (Offset((tile.$1 + .5) * unit, (tile.$2 + .5) * unit) - view.center)
            .distanceSquared;
    candidates.sort((a, b) => distance(a).compareTo(distance(b)));
    final selected = candidates.take(32);
    final found = <_SurfaceTile>[];
    for (final (x, y) in selected) {
      final key = '$x,$y';
      final old = _cache.remove(key);
      if (old != null) {
        _cache[key] = old;
        found.add(old);
        continue;
      }
      var rows = _embedded[key] as List?;
      if (rows == null && chunks != null && files != null) {
        final file = files[chunks[key] as int] as String;
        rows = _packs[file]?[key] as List?;
        if (rows == null &&
            _pending.length < 2 &&
            !_pending.contains(file) &&
            !_missing.contains(file) &&
            !_packs.containsKey(file)) {
          unawaited(_readTilePack(file));
        }
      }
      if (rows == null) continue;
      final xMeters = x * _tileSize, yMeters = y * _tileSize;
      final districtRoads = (rows[0] as List)
          .where((row) => region != 'gwangju' || (row as List)[0] < 2)
          .toList(growable: false);
      final roads = _roads(districtRoads, 1 / meters, xMeters, yMeters);
      final buildings = List.generate(3, (_) => Path());
      for (final footprint in (rows[1] as List).cast<List>()) {
        _path(
          buildings[footprint[0] as int],
          footprint,
          3,
          1 / meters,
          xMeters,
          yMeters,
          close: true,
        );
      }
      final tile = _SurfaceTile(roads, buildings);
      _cache[key] = tile;
      found.add(tile);
    }
    while (_cache.length > 54) {
      _cache.remove(_cache.keys.first);
    }
    return _windowTiles = found;
  }

  static void _path(
    Path path,
    List row,
    int index,
    double u,
    double x,
    double y, {
    bool close = false,
  }) {
    if (row.length - index < (close ? 6 : 4)) return;
    for (var i = index; i + 1 < row.length; i += 2) {
      final px = (x + (row[i] as num)) * u;
      final py = (y + (row[i + 1] as num)) * u;
      if (i == index) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    if (close) path.close();
  }

  static Map<(int, int), Path> _roads(List rows, double u, double x, double y) {
    final roads = <(int, int), Path>{};
    for (final row in rows.cast<List>()) {
      final key = (row[0] as int, row[1] as int);
      _path(roads.putIfAbsent(key, Path.new), row, 2, u, x, y);
    }
    return roads;
  }

  final _road = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  final _fill = Paint();

  static const roadEdge = Color(0xff393d34);
  static const roadColors = [
    Color(0xff676353),
    Color(0xff837b65),
    Color(0xff9e8d6f),
    Color(0xffc6a477),
  ];
  static const buildingColors = [
    Color(0xff96978d),
    Color(0xffb9ae90),
    Color(0xff919c92),
  ];

  void _drawRoads(
    Canvas canvas,
    Map<(int, int), Path> roads,
    double px, {
    required bool casing,
  }) {
    for (final row in roads.entries) {
      final (type, width) = row.key;
      final core = math.max(width / 2 / meters, (type >= 2 ? .72 : .34) / px);
      _road
        ..color = casing ? roadEdge : roadColors[type]
        ..strokeWidth = core + (casing ? .65 / px : 0);
      canvas.drawPath(row.value, _road);
    }
  }

  void render(Canvas canvas, Rect bounds, Rect visible, double screenScale) {
    canvas.save();
    canvas.clipRect(bounds);
    // Retain the underlying textured ground but distinguish city from foliage.
    canvas.drawRect(bounds, _fill..color = const Color(0x665a584a));
    canvas.drawPath(_water, _fill..color = const Color(0xff477d86));
    for (final row in _streams.entries) {
      _road
        ..strokeWidth = math.max(
          row.key / 2 / meters,
          (row.key >= 18 ? 1.35 : .55) / screenScale,
        )
        ..color = const Color(0xff61909a);
      canvas.drawPath(row.value, _road);
    }
    final pxPerMeter = screenScale / meters;
    final detailed = pxPerMeter >= .075;
    final local = detailed ? _visibleTiles(visible) : const <_SurfaceTile>[];
    if (detailed) {
      for (final tile in local) {
        _drawRoads(canvas, tile.roads, screenScale, casing: true);
      }
    }
    _drawRoads(canvas, _major, screenScale, casing: true);
    if (detailed) {
      for (final tile in local) {
        _drawRoads(canvas, tile.roads, screenScale, casing: false);
      }
    }
    _drawRoads(canvas, _major, screenScale, casing: false);
    for (final tile in local) {
      for (var i = 0; i < tile.buildings.length; i++) {
        final path = tile.buildings[i];
        canvas.save();
        canvas.translate(2.2 / meters, -2.2 / meters);
        canvas.drawPath(path, _fill..color = const Color(0x8030342c));
        canvas.restore();
        canvas.drawPath(path, _fill..color = buildingColors[i]);
      }
    }
    canvas.restore();
  }
}

class _SurfaceTile {
  const _SurfaceTile(this.roads, this.buildings);
  final Map<(int, int), Path> roads;
  final List<Path> buildings;
}
