import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/services.dart' show rootBundle;

const _root = 'assets/maps/daegu/osm';

class CityArt {
  final _images = <String, Image>{};
  final _tracks = <Path, Picture>{};
  bool _disposed = false;

  Future<void> load() async {
    await Future.wait(
      [
        'road',
        'rail',
        'apartment',
        'daegu-river-tile',
        'daegu-terrain-texture-concept',
      ].map((name) async {
        final data = await rootBundle.load('$_root/$name.png');
        final codec = await instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          targetWidth: name == 'apartment' ? 1024 : 512,
        );
        try {
          final image = (await codec.getNextFrame()).image;
          if (_disposed) {
            image.dispose();
          } else {
            _images[name] = image;
          }
        } finally {
          codec.dispose();
        }
      }),
    );
  }

  // The existing alpha mask defines river bends. Sample only open water.
  void material(Canvas canvas, Rect dst, bool water) {
    final image =
        _images[water ? 'daegu-river-tile' : 'daegu-terrain-texture-concept']!;
    final w = image.width.toDouble(), h = image.height.toDouble();
    canvas.drawImageRect(
      image,
      water ? Rect.fromLTRB(w * .36, 0, w * .64, h) : Rect.fromLTWH(0, 0, w, h),
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..blendMode = water ? BlendMode.srcATop : BlendMode.srcOver
        ..color = Color(water ? 0xc0ffffff : 0x34ffffff),
    );
  }

  Future<Picture?> district(int x, int y) async {
    final data = jsonDecode(
      await rootBundle.loadString('$_root/city/${x}_$y.json'),
    ) as List;
    if (_disposed) return null;
    final rec = PictureRecorder();
    final canvas = Canvas(rec);
    final origin = Offset(x * 1024.0, y * 1024.0);
    canvas.translate(-origin.dx, -origin.dy);
    canvas.clipRect(origin & const Size.square(1024), doAntiAlias: false);
    final mesh = _Ribbon(canvas, _images['road']!, .215, .79);
    for (final List road in data[0]) {
      mesh.add(_points(road, 1), road[0].toDouble());
    }
    mesh.flush();
    final roof = _images['apartment']!;
    final src = Rect.fromLTRB(
      .063 * roof.width,
      .114 * roof.height,
      .478 * roof.width,
      .266 * roof.height,
    );
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (final List b in data[1]) {
      final center = Offset(b[0].toDouble(), b[1].toDouble());
      const apartmentScale = 1.12;
      final footprint = Path()
        ..addPolygon([
          for (final point in _points(b, 5))
            center + (point - center) * apartmentScale,
        ], true);
      canvas.save();
      canvas.clipPath(footprint);
      canvas.translate(center.dx, center.dy);
      canvas.rotate(b[4].toDouble());
      final w = b[2].toDouble(), h = b[3].toDouble();
      canvas.drawImageRect(
        roof,
        src,
        Rect.fromLTWH(
          -w * apartmentScale / 2,
          -h * apartmentScale / 2,
          w * apartmentScale,
          h * apartmentScale,
        ),
        paint,
      );
      canvas.restore();
    }
    return rec.endRecording();
  }

  List<Offset> _points(List values, int start) => [
    for (var i = start; i < values.length; i += 2)
      Offset(values[i].toDouble(), values[i + 1].toDouble()),
  ];

  void tracks(Canvas canvas, Path path, double opacity, double pixelsPerUnit) {
    if (_disposed || !_images.containsKey('rail')) return;
    canvas.drawPicture(
      _tracks.putIfAbsent(path, () {
        final rec = PictureRecorder();
        final mesh = _Ribbon(
          Canvas(rec),
          _images['rail']!,
          .138,
          .862,
          opacity,
        );
        for (final metric in path.computeMetrics()) {
          final steps = (metric.length * pixelsPerUnit / 4).ceil();
          if (steps == 0) continue;
          mesh.add([
            for (var i = 0; i <= steps; i++)
              metric.getTangentForOffset(metric.length * i / steps)!.position,
          ], 13.5 / pixelsPerUnit);
        }
        mesh.flush();
        return rec.endRecording();
      }),
    );
  }

  void dispose() {
    _disposed = true;
    for (final p in _tracks.values) {
      p.dispose();
    }
    for (final i in _images.values) {
      i.dispose();
    }
    _tracks.clear();
    _images.clear();
  }
}

// Adjacent strips share a cross-section at every bend. Texture distance
// accumulates along the centerline, independent of the viewport or tile.
class _Ribbon {
  _Ribbon(this.canvas, this.image, this.left, this.right, [this.alpha = 1]);
  final Canvas canvas;
  final Image image;
  final double left, right, alpha;
  final _xy = <double>[], _uv = <double>[];
  void add(List<Offset> points, double width) {
    final p = <Offset>[];
    for (final point in points) {
      if (p.isEmpty || (point - p.last).distance > width * .025) p.add(point);
    }
    if (p.length < 2) return;
    final normals = <Offset>[];
    for (var i = 1; i < p.length; i++) {
      final d = p[i] - p[i - 1];
      normals.add(Offset(-d.dy, d.dx) / d.distance);
    }
    var v = 0.0;
    Offset? prev;
    for (var i = 0; i < p.length; i++) {
      final a = normals[i == 0 ? 0 : i - 1],
          b = normals[i == p.length - 1 ? i - 1 : i];
      final n = a + b;
      final normal = n.distance < .01 ? b : n / n.distance;
      final side =
          normal *
          (width * .5 / math.max(.65, normal.dx * b.dx + normal.dy * b.dy));
      if (prev != null) {
        final next =
            v +
            (p[i] - p[i - 1]).distance * image.width * (right - left) / width;
        void vertex(Offset pt, double u, double t) {
          _xy.addAll([pt.dx, pt.dy]);
          _uv.addAll([u * image.width, t]);
        }

        final l = p[i - 1] - prev, r = p[i - 1] + prev;
        vertex(l, left, v);
        vertex(r, right, v);
        vertex(p[i] - side, left, next);
        vertex(r, right, v);
        vertex(p[i] + side, right, next);
        vertex(p[i] - side, left, next);
        v = next;
        if (_xy.length >= 60000) flush();
      }
      prev = side;
    }
  }

  void flush() {
    if (_xy.isEmpty) return;
    final vertices = Vertices.raw(
      VertexMode.triangles,
      Float32List.fromList(_xy),
      textureCoordinates: Float32List.fromList(_uv),
    );
    final shader = ImageShader(
      image,
      TileMode.clamp,
      TileMode.repeated,
      Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
      filterQuality: FilterQuality.medium,
    );
    canvas.drawVertices(
      vertices,
      BlendMode.srcOver,
      Paint()
        ..shader = shader
        ..color = const Color(0xffffffff).withValues(alpha: alpha),
    );
    vertices.dispose();
    shader.dispose();
    _xy.clear();
    _uv.clear();
  }
}
