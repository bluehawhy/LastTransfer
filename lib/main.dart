import 'dart:convert';

import 'battle.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart' hide Matrix4;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const LastTransferApp());

class LastTransferApp extends StatelessWidget {
  const LastTransferApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '최후의 환승역',
    theme: ThemeData(
      brightness: Brightness.dark,
      colorSchemeSeed: const Color(0xffffc67e),
      scaffoldBackgroundColor: const Color(0xff091522),
      useMaterial3: true,
    ),
    home: const MapScreen(),
  );
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const towers = ['경비 초소', '산탄 포대'];
  Map<String, dynamic>? network;
  ui.Image? terrain;
  Object? error;
  String selected = '반월당';
  String tower = towers.first;
  String filter = '전체';
  Battle? battle;
  Map<String, String> get placements => battle!.placements;
  final transform = TransformationController();
  DaeguGame? game;

  @override
  void initState() {
    super.initState();
    loadMap();
  }

  Future<void> loadMap() async {
    try {
      final raw = await rootBundle.loadString('design/daegu-stations.json');
      final landmarks = jsonDecode(
        await rootBundle.loadString('prototype/landmarks.json'),
      ) as List;
      final bytes = await rootBundle.load('prototype/daegu-terrain.png');
      final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      if (!mounted) {
        image.dispose();
        return;
      }
      final data = jsonDecode(raw) as Map<String, dynamic>;
      setState(() {
        network = data;
        battle = Battle(data);
        terrain = image;
        game = DaeguGame(
          data,
          image,
          landmarks,
          () => selected,
          () => filter,
          battle!,
        );
      });
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  void dispose() {
    transform.dispose();
    terrain?.dispose();
    super.dispose();
  }

  void selectAt(Offset point) {
    final station = game?.stationAt(point);
    if (station != null) setState(() => selected = station);
  }

  @override
  Widget build(BuildContext context) {
    final data = network;
    if (error != null) {
      return Scaffold(body: Center(child: Text('지도를 불러오지 못했습니다: $error')));
    }
    if (data == null || game == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final stations = data['stations'] as Map<String, dynamic>;
    final ids = stations.keys.toList()..sort();
    final info = stations[selected] as Map<String, dynamic>;
    final adjacent = (data['connections'] as List)
        .where((edge) => (edge['stations'] as List).contains(selected))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('최후의 환승역 · 대구'),
        actions: [
          Center(child: Text('코인 ${battle!.coins} · 방어 ${battle!.lives}  ')),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 850;
          final map = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    for (final type in ['전체', '지하', '지상', '고가', '혼합', '미확인'])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(type),
                          selected: filter == type,
                          onSelected: (_) => setState(() => filter = type),
                        ),
                      ),
                    IconButton(
                      onPressed: () => transform.value = Matrix4.identity(),
                      tooltip: '지도 초기화',
                      icon: const Icon(Icons.center_focus_strong),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ClipRect(
                  child: InteractiveViewer(
                    transformationController: transform,
                    minScale: 1,
                    maxScale: 5,
                    boundaryMargin: const EdgeInsets.all(100),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (event) {
                            final x =
                                event.localPosition.dx * 1200 / box.maxWidth;
                            final y =
                                event.localPosition.dy * 820 / box.maxHeight;
                            selectAt(Offset(x, y));
                          },
                          child: GameWidget(game: game!),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  '지하 보라 · 지상 초록 · 고가 주황 · 혼합 흰 점 · © OpenStreetMap contributors',
                  style: TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ),
            ],
          );
          final controls = SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '턴 ${battle!.turn} · 타워 ${placements.length}/12',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(battle!.message),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: battle!.status == 'playing'
                      ? () => setState(() => battle!.advance())
                      : () => setState(() {
                          battle = Battle(data);
                          game!.battle = battle!;
                        }),
                  icon: Icon(
                    battle!.status == 'playing'
                        ? Icons.play_arrow
                        : Icons.refresh,
                  ),
                  label: Text(battle!.status == 'playing' ? '다음 턴' : '다시 시작'),
                ),
                const SizedBox(height: 12),
                Text(
                  selected,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  '${(info['lines'] as List).join(' · ')}'
                  '${selected == '반월당' ? ' · 방어 목표 후보' : ''}',
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  decoration: const InputDecoration(labelText: '역 선택'),
                  items: [
                    for (final id in ids)
                      DropdownMenuItem(
                        value: id,
                        child: Text(stations[id]['name']),
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) setState(() => selected = id);
                  },
                ),
                const SizedBox(height: 12),
                for (final edge in adjacent)
                  Builder(
                    builder: (context) {
                      final pair = edge['stations'] as List;
                      final other = pair.first == selected
                          ? pair.last
                          : pair.first;
                      return TextButton(
                        onPressed: () =>
                            setState(() => selected = other as String),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '$other · ${(edge['lines'] as List).join(', ')}',
                          ),
                        ),
                      );
                    },
                  ),
                DropdownButtonFormField<String>(
                  initialValue: tower,
                  decoration: const InputDecoration(labelText: '타워 종류'),
                  items: [
                    for (final item in towers)
                      DropdownMenuItem(value: item, child: Text(item)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => tower = value);
                  },
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed:
                      placements.containsKey(selected) ||
                          placements.length >= 12 ||
                          battle!.coins < 30 ||
                          battle!.status != 'playing'
                      ? null
                      : () => setState(() => battle!.place(selected, tower)),
                  child: Text(
                    placements.containsKey(selected)
                        ? '${placements[selected]} 배치됨'
                        : '이 역에 배치 · 30코인',
                  ),
                ),
              ],
            ),
          );
          if (wide) {
            return Row(
              children: [
                Expanded(child: map),
                SizedBox(width: 300, child: controls),
              ],
            );
          }
          return Column(
            children: [
              SizedBox(height: constraints.maxHeight * .56, child: map),
              Expanded(child: controls),
            ],
          );
        },
      ),
    );
  }
}

class DaeguGame extends FlameGame {
  DaeguGame(
    this.network,
    this.terrain,
    this.landmarks,
    this.selected,
    this.filter,
    this.battle,
  );
  final Map<String, dynamic> network;
  final ui.Image terrain;
  final List landmarks;
  final String Function() selected;
  final String Function() filter;
  Battle battle;
  Map<String, String> get placements => battle.placements;
  static const colors = {
    'underground': Color(0xffb293ff),
    'surface': Color(0xff65e8af),
    'elevated': Color(0xffffbc67),
    'unknown': Color(0xff8c9cae),
  };
  static const names = {
    '지하': 'underground',
    '지상': 'surface',
    '고가': 'elevated',
    '미확인': 'unknown',
  };

  Offset project(double lon, double lat) {
    List<double> merc(double x, double y) => [
      (x + 180) / 360,
      (1 -
              math.log(
                    math.tan(y * math.pi / 180) +
                        1 / math.cos(y * math.pi / 180),
                  ) /
                  math.pi) /
          2,
    ];
    final bounds = network['bounds'] as List;
    final topLeft = merc(bounds[0].toDouble(), bounds[3].toDouble());
    final bottomRight = merc(bounds[2].toDouble(), bounds[1].toDouble());
    final point = merc(lon, lat);
    final scale = math.min(
      1200 / (bottomRight[0] - topLeft[0]),
      820 / (bottomRight[1] - topLeft[1]),
    );
    final x =
        (1200 - (bottomRight[0] - topLeft[0]) * scale) / 2 +
        (point[0] - topLeft[0]) * scale;
    final y =
        (820 - (bottomRight[1] - topLeft[1]) * scale) / 2 +
        (point[1] - topLeft[1]) * scale;
    return Offset(70 + x - .16 * y, 105 + .72 * y);
  }

  Map<String, Offset> get points => {
    for (final entry in (network['stations'] as Map<String, dynamic>).entries)
      entry.key: project(
        entry.value['lon'].toDouble(),
        entry.value['lat'].toDouble(),
      ),
  };

  String? stationAt(Offset point) {
    String? best;
    var distance = 22.0;
    for (final entry in points.entries) {
      final d = (entry.value - point).distance;
      if (d < distance) {
        best = entry.key;
        distance = d;
      }
    }
    return best;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    canvas.save();
    canvas.scale(size.x / 1200, size.y / 820);
    canvas.drawColor(const Color(0xff202e36), BlendMode.src);
    canvas.save();
    canvas.translate(70, 105);
    canvas.transform(Matrix4.skewX(-math.atan(.16 / .72)).storage);
    canvas.scale(1, .72);
    canvas.drawImageRect(
      terrain,
      Rect.fromLTWH(0, 0, terrain.width.toDouble(), terrain.height.toDouble()),
      const Rect.fromLTWH(0, 0, 1200, 820),
      Paint(),
    );
    canvas.restore();
    for (final landmark in landmarks) {
      if (landmark['type'] == 'townhall') continue;
      final point = project(
        landmark['lon'].toDouble(),
        landmark['lat'].toDouble(),
      );
      canvas.drawRect(
        Rect.fromCenter(center: point, width: 5, height: 5),
        Paint()..color = const Color(0xffffcb82),
      );
    }
    final positions = points;
    void drawLine(Offset a, Offset b, String type, bool active) {
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = active
              ? colors[type] ?? colors['unknown']!
              : const Color(0xff526476)
          ..strokeWidth = active ? 4 : 1.5
          ..strokeCap = StrokeCap.round,
      );
    }

    for (final edge in network['connections'] as List) {
      final pair = edge['stations'] as List;
      final a = positions[pair[0]]!;
      final b = positions[pair[1]]!;
      for (final line in edge['lines'] as List) {
        final profile = edge['track_profile'][line];
        final type = profile['type'] as String;
        final active =
            filter() == '전체' ||
            filter() == '혼합' && type == 'mixed' ||
            names[filter()] == type;
        if (type == 'mixed') {
          final middle = Offset.lerp(a, b, .5)!;
          final sections = profile['game_sections'] as List;
          drawLine(
            a,
            middle,
            sections[0]['type'],
            active || names[filter()] == sections[0]['type'],
          );
          drawLine(
            middle,
            b,
            sections[1]['type'],
            active || names[filter()] == sections[1]['type'],
          );
          canvas.drawCircle(middle, 2.5, Paint()..color = Colors.white);
        } else {
          drawLine(a, b, type, active);
        }
      }
    }
    for (final zombie in battle.zombies) {
      final a = positions[zombie.path[zombie.edge]]!;
      final b = zombie.edge + 1 < zombie.path.length
          ? positions[zombie.path[zombie.edge + 1]]!
          : a;
      final length = zombie.edge + 1 < zombie.path.length
          ? battle.distance(
              zombie.path[zombie.edge],
              zombie.path[zombie.edge + 1],
            )
          : 1.0;
      final point = Offset.lerp(a, b, (zombie.progress / length).clamp(0, 1))!;
      canvas.drawCircle(point, 7, Paint()..color = const Color(0xffff617b));
      canvas.drawCircle(point, 3, Paint()..color = Colors.white);
    }
    for (final entry in positions.entries) {
      final station = network['stations'][entry.key];
      final important = entry.key == selected() || entry.key == '반월당';
      if (important) {
        canvas.drawCircle(
          entry.value,
          11,
          Paint()..color = const Color(0x55ffca82),
        );
      }
      canvas.drawCircle(
        entry.value,
        important ? 5.5 : 3.5,
        Paint()
          ..color = placements.containsKey(entry.key)
              ? const Color(0xff65e8af)
              : important
              ? const Color(0xffffca82)
              : Colors.white,
      );
      if (important || station['degree'] == 1) {
        final painter = TextPainter(
          text: TextSpan(
            text: entry.key,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(canvas, entry.value + const Offset(7, -16));
      }
    }
    canvas.restore();
  }
}
