import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Streams only visible map textures. The preview remains behind missing tiles.
class DaeguTileMap {
  static const assetRoot = 'assets/maps/daegu/osm';
  static const sourceWidth = 40960.0;
  static const sourceHeight = 22528.0;
  static const columns = 40;
  static const rows = 22;
  static const tileSize = 1024.0;
  static const metersPerPixel = 0.967699190398124;
  static const _memoryLimit = 48 * 1024 * 1024;
  static const _apocalypseArtTiles = {
    '16_11', '17_11', '18_11', '19_11',
    '16_12', '17_12', '18_12', '19_12',
  };

  final _cache = LinkedHashMap<String, ui.Image>();
  final _loading = <String>{};
  final _attempts = <String, int>{};
  final _retryAfter = <String, DateTime>{};
  Map<String, _Tile> _wanted = {};
  int _bytes = 0;
  bool _disposed = false;

  void render(
    ui.Canvas canvas, {
    required ui.Rect visible,
    required double mapWidth,
    required double screenPixelsPerUnit,
  }) {
    if (_disposed) return;
    final pixelsPerUnit = sourceWidth / mapWidth;
    final screenScale = screenPixelsPerUnit / pixelsPerUnit;
    if (screenScale < .16) {
      _wanted = {};
      _trim();
      return;
    }
    // Keep the 1 m/px source detail available before close zoom. In particular,
    // a 100 m view should never be upscaled from the 257 px preview decode.
    final decodeSize = screenScale < .2 ? 257 : screenScale < .35 ? 514 : 1028;
    final unit = tileSize / pixelsPerUnit;
    final x0 = (visible.left / unit).floor().clamp(0, columns - 1);
    final x1 = (visible.right / unit).floor().clamp(0, columns - 1);
    final y0 = (visible.top / unit).floor().clamp(0, rows - 1);
    final y1 = (visible.bottom / unit).floor().clamp(0, rows - 1);
    final tiles = <_Tile>[];
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        tiles.add(_Tile(x, y, decodeSize));
      }
    }
    tiles.sort((a, b) {
      double distance(_Tile t) =>
          (ui.Offset((t.x + .5) * unit, (t.y + .5) * unit) - visible.center).distanceSquared;
      return distance(a).compareTo(distance(b));
    });
    _wanted = {for (final tile in tiles) tile.key: tile};
    // Apply the apocalypse palette at render time so the OSM tile geometry
    // stays exact and sharp at every zoom level.
    final mapPaint = ui.Paint()
      ..filterQuality = ui.FilterQuality.high
      ..colorFilter = const ui.ColorFilter.matrix(<double>[
        .50, .18, .05, 0, -90,
        .18, .42, .10, 0, -84,
        .08, .15, .32, 0, -58,
        0, 0, 0, 1, 0,
      ]);
    final artPaint = ui.Paint()..filterQuality = ui.FilterQuality.high;
    for (final tile in tiles) {
      final image = _cache.remove(tile.key);
      if (image == null) continue;
      _cache[tile.key] = image;
      final ratio = image.width / 1028;
      canvas.drawImageRect(
        image,
        ui.Rect.fromLTWH(2 * ratio, 2 * ratio, 1024 * ratio, 1024 * ratio),
        ui.Rect.fromLTWH(tile.x * unit, tile.y * unit, unit, unit),
        _apocalypseArtTiles.contains('${tile.x}_${tile.y}') ? artPaint : mapPaint,
      );
    }
    _trim();
    _pump();
  }

  void _pump() {
    if (_disposed) return;
    for (final tile in _wanted.values) {
      if (_loading.length >= 8) break;
      if (_cache.containsKey(tile.key) || _loading.contains(tile.key)) continue;
      if ((_attempts[tile.key] ?? 0) >= 3) continue;
      if (_retryAfter[tile.key]?.isAfter(DateTime.now()) ?? false) continue;
      _loading.add(tile.key);
      _load(tile);
    }
  }

  Future<void> _load(_Tile tile) async {
    ui.Codec? codec;
    try {
      final bytes = await rootBundle.load('$assetRoot/tiles/${tile.x}_${tile.y}.webp');
      if (_disposed) return;
      codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        targetWidth: tile.decodeSize,
      );
      final image = (await codec.getNextFrame()).image;
      if (_disposed || !_wanted.containsKey(tile.key)) {
        image.dispose();
      } else {
        _cache[tile.key] = image;
        _bytes += image.width * image.height * 4;
        _trim();
      }
    } catch (error) {
      _attempts.update(tile.key, (value) => value + 1, ifAbsent: () => 1);
      _retryAfter[tile.key] = DateTime.now().add(const Duration(seconds: 5));
      debugPrint('Daegu map tile ${tile.key}: $error');
    } finally {
      codec?.dispose();
      _loading.remove(tile.key);
      _pump();
    }
  }

  void _trim() {
    for (final key in _cache.keys.toList()) {
      if (_bytes <= _memoryLimit) break;
      if (_wanted.containsKey(key)) continue;
      final image = _cache.remove(key)!;
      _bytes -= image.width * image.height * 4;
      image.dispose();
    }
  }

  void dispose() {
    _disposed = true;
    for (final image in _cache.values) {
      image.dispose();
    }
    _cache.clear();
    _wanted.clear();
    _bytes = 0;
  }
}

class _Tile {
  const _Tile(this.x, this.y, this.decodeSize);
  final int x;
  final int y;
  final int decodeSize;
  String get key => '${x}_${y}_$decodeSize';
}
