import 'city_art.dart';

import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Streams only visible map textures. The preview remains behind missing tiles.
class DaeguTileMap {
  final art = CityArt();
  late final Future<void> _ready = art.load();
  static const assetRoot = 'assets/maps/daegu/osm';
  static const sourceWidth = 40960.0;
  static const sourceHeight = 22528.0;
  static const columns = 40;
  static const rows = 22;
  static const tileSize = 1024.0;
  static const metersPerPixel = 0.967699190398124;
  static const _memoryLimit = 48 * 1024 * 1024;
  final _cache = LinkedHashMap<String, _TileImages>();
  final _loading = <String>{};
  final _attempts = <String, int>{};
  final _retryAfter = <String, DateTime>{};
  Map<String, _Tile> _wanted = {};
  int _bytes = 0;
  bool _disposed = false;

  bool render(
    ui.Canvas canvas, {
    required ui.Rect visible,
    required double mapWidth,
    required double screenPixelsPerUnit,
  }) {
    if (_disposed) return false;
    final pixelsPerUnit = sourceWidth / mapWidth;
    final screenScale = screenPixelsPerUnit / pixelsPerUnit;
    if (screenScale < .16) {
      _wanted = {};
      _trim();
      return false;
    }
    // Keep the 1 m/px source detail available before close zoom. In particular,
    // a 100 m view should never be upscaled from the 257 px preview decode.
    final decodeSize = screenScale < .2
        ? 257
        : screenScale < .35
        ? 514
        : 1028;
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
          (ui.Offset((t.x + .5) * unit, (t.y + .5) * unit) - visible.center)
              .distanceSquared;
      return distance(a).compareTo(distance(b));
    });
    _wanted = {for (final tile in tiles) tile.key: tile};
    // Keep the map visually coherent while a new view is loading: the
    // overview stays visible until every tile for this viewport is ready.
    _pump();
    if (tiles.any((tile) => !_cache.containsKey(tile.key))) {
      _trim();
      return false;
    }
    // Keep terrain, water, roads, and buildings as separate georeferenced
    // assets. Draw them in depth order so every zoom uses the same map layout.
    final overviewBlendPaint = ui.Paint()
      ..filterQuality = ui.FilterQuality.high
      // Let the shared 3200×1760 overview art carry its haze, lighting, and
      // broad terrain colors into the close-up tiles. OSM detail layers stay
      // fully opaque above it, so roads, buildings, and water remain crisp.
      ..color = const ui.Color(0x99ffffff);
    final detailPaint = ui.Paint()..filterQuality = ui.FilterQuality.high;
    for (final tile in tiles) {
      final layers = _cache.remove(tile.key);
      if (layers == null) continue;
      _cache[tile.key] = layers;
      final destination = ui.Rect.fromLTWH(
        tile.x * unit,
        tile.y * unit,
        unit,
        unit,
      );
      void draw(int index, ui.Paint paint) {
        final image = layers.images[index];
        final ratio = image.width / 1028;
        canvas.drawImageRect(
          image,
          ui.Rect.fromLTWH(2 * ratio, 2 * ratio, 1024 * ratio, 1024 * ratio),
          destination,
          paint,
        );
      }

      draw(0, overviewBlendPaint);
      // Mirror alternating tiles so adjacent material edges sample the same pixels.
      canvas.save();
      canvas.translate(destination.center.dx, destination.center.dy);
      canvas.scale(tile.x.isOdd ? -1.0 : 1.0, tile.y.isOdd ? -1.0 : 1.0);
      canvas.translate(-destination.center.dx, -destination.center.dy);
      art.material(canvas, destination, false);
      canvas.restore();
      canvas.saveLayer(destination, ui.Paint());
      draw(1, detailPaint);
      canvas.translate(destination.center.dx, destination.center.dy);
      canvas.scale(tile.x.isOdd ? -1.0 : 1.0, tile.y.isOdd ? -1.0 : 1.0);
      canvas.translate(-destination.center.dx, -destination.center.dy);
      art.material(canvas, destination, true);
      canvas.restore();
      draw(2, detailPaint);
      draw(3, detailPaint);
      canvas.save();
      canvas.translate(destination.left, destination.top);
      canvas.scale(unit / 1024);
      final district = layers.district;
      if (district != null) canvas.drawPicture(district);
      canvas.restore();
    }
    _trim();
    _pump();
    return true;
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
    final images = <ui.Image>[];
    try {
      await _ready;
      if (_disposed || !_wanted.containsKey(tile.key)) return;
      images.addAll(
        await Future.wait([
          for (final layer in const ['ground', 'water', 'roads', 'buildings'])
            _loadLayer(layer, tile),
        ], cleanUp: (image) => image.dispose()),
      );
      ui.Picture? district;
      try {
        district = await art.district(tile.x, tile.y);
      } on FlutterError catch (error) {
        // Vector city details are supplemental. Missing detail data must not
        // discard the complete raster tile (ground, water, roads, buildings).
        debugPrint('Daegu vector tile ${tile.x}_${tile.y} skipped: $error');
      } on FormatException catch (error) {
        debugPrint('Daegu vector tile ${tile.x}_${tile.y} invalid: $error');
      }
      if (_disposed || !_wanted.containsKey(tile.key)) {
        district?.dispose();
        for (final image in images) {
          image.dispose();
        }
      } else {
        final tileImages = _TileImages(images, district);
        _cache[tile.key] = tileImages;
        _bytes += tileImages.byteCount;
        _trim();
      }
    } catch (error) {
      for (final image in images) {
        image.dispose();
      }
      _attempts.update(tile.key, (value) => value + 1, ifAbsent: () => 1);
      _retryAfter[tile.key] = DateTime.now().add(const Duration(seconds: 5));
      debugPrint('Daegu map tile ${tile.key}: $error');
    } finally {
      _loading.remove(tile.key);
      _pump();
    }
  }

  Future<ui.Image> _loadLayer(String layer, _Tile tile) async {
    final bytes = await rootBundle.load(
      '$assetRoot/tiles/$layer/${tile.x}_${tile.y}.webp',
    );
    final codec = await ui.instantiateImageCodec(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      targetWidth: tile.decodeSize,
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  void _trim() {
    for (final key in _cache.keys.toList()) {
      if (_bytes <= _memoryLimit) break;
      if (_wanted.containsKey(key)) continue;
      final images = _cache.remove(key)!;
      _bytes -= images.byteCount;
      images.dispose();
    }
  }

  void dispose() {
    _disposed = true;
    art.dispose();
    for (final images in _cache.values) {
      images.dispose();
    }
    _cache.clear();
    _wanted.clear();
    _bytes = 0;
  }
}

class _TileImages {
  const _TileImages(this.images, this.district);
  final ui.Picture? district;
  final List<ui.Image> images;
  int get byteCount =>
      images.fold(0, (sum, image) => sum + image.width * image.height * 4);
  void dispose() {
    district?.dispose();
    for (final image in images) {
      image.dispose();
    }
  }
}

class _Tile {
  const _Tile(this.x, this.y, this.decodeSize);
  final int x;
  final int y;
  final int decodeSize;
  String get key => '${x}_${y}_$decodeSize';
}
