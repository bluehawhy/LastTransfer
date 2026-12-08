import 'dart:convert';
import 'dart:async';

import 'progression.dart';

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
    home: const WelcomeScreen(),
  );
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final progress = Progression();
  void open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(28),
          children: [
            const Icon(
              Icons.subway_rounded,
              size: 76,
              color: Color(0xffffc67e),
            ),
            const SizedBox(height: 20),
            Text(
              '최후의 환승역',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 8),
            const Text('마지막 환승역을 지켜라', textAlign: TextAlign.center),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: () => open(MainMenu(progress: progress)),
              child: const Text('시작하기'),
            ),
          ],
        ),
      ),
    ),
  );
}

class MainMenu extends StatefulWidget {
  const MainMenu({super.key, required this.progress});
  final Progression progress;
  @override
  State<MainMenu> createState() => _MainMenuState();
}

class _MainMenuState extends State<MainMenu> {
  void open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('최후의 환승역')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              '스테이지 ${widget.progress.stage}',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text('보유 코인 ${widget.progress.coins}'),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => open(StageScreen(progress: widget.progress)),
              icon: const Icon(Icons.play_arrow),
              label: const Text('스테이지'),
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => open(UpgradeScreen(progress: widget.progress)),
              icon: const Icon(Icons.upgrade),
              label: const Text('업그레이드'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => open(SettingsScreen(progress: widget.progress)),
              icon: const Icon(Icons.settings),
              label: const Text('설정'),
            ),
          ],
        ),
      ),
    ),
  );
}

class StageScreen extends StatefulWidget {
  const StageScreen({super.key, required this.progress});
  final Progression progress;
  @override
  State<StageScreen> createState() => _StageScreenState();
}

class _StageScreenState extends State<StageScreen> {
  Progression get progress => widget.progress;
  @override
  Widget build(BuildContext context) {
    final tier = (progress.stage - 1) ~/ 40;
    final titles = ['노멀', '중급', '고급', '하드코어'];
    final first = tier * 40 + 1;
    return Scaffold(
      appBar: AppBar(title: const Text('스테이지 선택')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  '${titles[tier]} · 스테이지 ${progress.stage}/160',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Text('현재 스테이지를 선택하세요 · 대구 지도 테스트'),
              ],
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 110,
                mainAxisSpacing: 16,
                crossAxisSpacing: 12,
                childAspectRatio: .85,
              ),
              itemCount: 40,
              itemBuilder: (context, index) {
                final number = first + index;
                final current = number == progress.stage;
                final cleared = number < progress.stage;
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: current
                      ? () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => MapScreen(progress: progress),
                            ),
                          );
                          if (mounted) setState(() {});
                        }
                      : null,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: current
                              ? const Color(0xffffc67e)
                              : const Color(0xff263544),
                          border: Border.all(
                            color: current
                                ? Colors.white
                                : const Color(0xff617181),
                            width: current ? 3 : 1,
                          ),
                        ),
                        child: Center(
                          child: current
                              ? Text(
                                  '$number',
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 19,
                                  ),
                                )
                              : Icon(
                                  cleared ? Icons.check : Icons.lock,
                                  color: Colors.white54,
                                ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        current
                            ? '도전'
                            : cleared
                            ? '완료'
                            : '$number',
                        style: TextStyle(
                          color: current
                              ? const Color(0xffffc67e)
                              : Colors.white54,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              '이전 스테이지는 다시 선택할 수 없습니다.',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }
}

class UpgradeScreen extends StatefulWidget {
  const UpgradeScreen({super.key, required this.progress});
  final Progression progress;
  @override
  State<UpgradeScreen> createState() => _UpgradeScreenState();
}

class _UpgradeScreenState extends State<UpgradeScreen> {
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('타워 업그레이드')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '보유 코인 ${widget.progress.coins}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        const Text('레벨은 건설한 타워의 공격력에 적용됩니다. 특수 효과는 추후 구현 예정입니다.'),
        for (final name in towerNames)
          Builder(
            builder: (context) {
              final level = widget.progress.levels[name];
              final cost = level == null
                  ? widget.progress.unlockCost
                  : widget.progress.upgradeCost(name);
              return Card(
                child: ListTile(
                  title: Text(name),
                  subtitle: Text(level == null ? '잠김' : 'Lv.$level / 10'),
                  trailing: FilledButton.tonal(
                    onPressed: widget.progress.coins < cost || level == 10
                        ? null
                        : () => setState(() {
                            if (level == null) {
                              widget.progress.unlock(name);
                            } else {
                              widget.progress.upgrade(name);
                            }
                          }),
                    child: Text(
                      level == 10
                          ? '최대'
                          : '${level == null ? '해금' : '강화'} · $cost',
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    ),
  );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.progress});
  final Progression progress;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('설정')),
    body: ListView(
      children: [
        SwitchListTile(
          title: const Text('사운드'),
          subtitle: const Text('사운드는 추후 추가 예정'),
          value: widget.progress.sound,
          onChanged: (value) => setState(() => widget.progress.sound = value),
        ),
        const ListTile(
          title: Text('테스트 버전'),
          subtitle: Text('진행 상황은 앱을 종료하면 초기화됩니다.'),
        ),
      ],
    ),
  );
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.progress});
  final Progression progress;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  List<String> get towers => widget.progress.levels.keys.toList();
  Map<String, dynamic>? network;
  ui.Image? terrain;
  Object? error;
  String selected = '반월당';
  String tower = towerNames.first;
  Timer? ticker;
  final watch = Stopwatch();
  int lastTick = 0;
  bool rewarded = false;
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
        battle = Battle(
          data,
          towerLevels: widget.progress.levels,
          onCoinsChanged: (value) => widget.progress.coins = value,
        )..coins = widget.progress.coins;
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
      watch.start();
      ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!mounted || battle == null) return;
        final now = watch.elapsedMilliseconds;
        final dt = (now - lastTick) / 1000;
        lastTick = now;
        setState(() {
          battle!.update(dt);
          if (battle!.status == 'won' && !rewarded) {
            rewarded = true;
            widget.progress.stage = math.min(160, widget.progress.stage + 1);
          }
        });
      });
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    watch.stop();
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
                  '${battle!.bossSpawned ? '보스전' : '보스 출현까지 ${math.max(0, (battle!.duration - battle!.elapsed).ceil())}초'} · 타워 ${placements.length}/12',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(battle!.message),
                const SizedBox(height: 8),
                if (battle!.status != 'playing')
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back),
                    label: Text(
                      battle!.status == 'won' ? '스테이지 선택으로' : '재도전 준비',
                    ),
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
      canvas.drawCircle(
        point,
        zombie.boss ? 13 : 7,
        Paint()
          ..color = zombie.boss
              ? const Color(0xffffb347)
              : const Color(0xffff617b),
      );
      canvas.drawCircle(point, 3, Paint()..color = Colors.white);
      final label = TextPainter(
        text: TextSpan(
          text: zombie.boss ? '보스 좀비' : '좀비',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            shadows: [Shadow(color: Colors.black, blurRadius: 5)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, point + const Offset(9, -19));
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
      if (important ||
          station['degree'] == 1 ||
          placements.containsKey(entry.key)) {
        final painter = TextPainter(
          text: TextSpan(
            text: placements.containsKey(entry.key)
                ? '${entry.key} · ${placements[entry.key]}'
                : entry.key,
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
