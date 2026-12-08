import 'dart:convert';
import 'dart:async';

import 'progression.dart';
import 'ui/game_style.dart';
import 'ui/global_banner.dart';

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
    debugShowCheckedModeBanner: false,
    title: '최후의 환승역',
    theme: gameTheme(),
    builder: (context, child) =>
        GameAppFrame(child: child ?? const SizedBox.shrink()),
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
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
            shrinkWrap: true,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Eyebrow('LAST TRANSFER'),
                  ResourceChip(
                    icon: Icons.sensors,
                    value: '방어 신호 수신',
                    color: mist,
                  ),
                ],
              ),
              const SizedBox(height: 38),
              const Text(
                '지상은 무너졌다.\n마지막 노선은 아직 살아 있다.',
                style: TextStyle(color: mist, height: 1.6),
              ),
              const SizedBox(height: 16),
              const Text(
                '최후의\n환승역',
                style: TextStyle(
                  fontSize: 58,
                  height: 1.07,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -3,
                ),
              ),
              const StationScene(height: 260),
              const Eyebrow('SURVIVE THE LAST LINE'),
              const SizedBox(height: 10),
              const Text(
                '역을 요새로, 노선을 방어선으로.',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                '밀려오는 감염체를 저지하고 반월당을 지켜내세요.',
                style: TextStyle(color: mist, height: 1.6),
              ),
              const SizedBox(height: 26),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MainMenu(progress: progress),
                  ),
                ),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('방어 작전 시작'),
              ),
              const SizedBox(height: 18),
              const Text(
                '개발 버전 · 진행 상황은 앱 종료 시 초기화됩니다.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: mist),
              ),
            ],
          ),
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
    appBar: AppBar(
      title: const Text('작전 본부'),
      actions: [
        ResourceChip(
          icon: Icons.toll_rounded,
          value: '${widget.progress.coins}',
        ),
        IconButton(
          onPressed: () => open(SettingsScreen(progress: widget.progress)),
          tooltip: '설정',
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            const Eyebrow('OPERATION / DAEGU'),
            const SizedBox(height: 10),
            const Text(
              '오늘도, 이 역을 지킨다.',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
              ),
            ),
            const StationScene(height: 240),
            GamePanel(
              accent: signal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: Eyebrow('다음 방어 작전')),
                      Text(
                        'STAGE ${widget.progress.stage.toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          color: signal,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '반월당 방어선',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '대구 노선망 · 목표역을 지키고 보스를 처치하세요.',
                    style: TextStyle(color: mist, height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  const Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ResourceChip(icon: Icons.security, value: '내구도 5'),
                      ResourceChip(icon: Icons.apartment, value: '타워 최대 12기'),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () =>
                          open(StageScreen(progress: widget.progress)),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('작전 준비'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GamePanel(
              child: Row(
                children: [
                  const Icon(
                    Icons.precision_manufacturing_outlined,
                    color: signal,
                    size: 32,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '타워 무기고',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${widget.progress.levels.length} / 7종 해금 · 방어 전력 강화',
                          style: const TextStyle(color: mist, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        open(UpgradeScreen(progress: widget.progress)),
                    tooltip: '타워 무기고',
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ],
              ),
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
    final first = tier * 40 + 1;
    final titles = ['노멀', '중급', '고급', '하드코어'];
    return Scaffold(
      appBar: AppBar(title: const Text('작전 준비')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              Eyebrow('CAMPAIGN / ${titles[tier]}'),
              const SizedBox(height: 12),
              Text(
                '방어 작전 ${progress.stage.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 18),
              GamePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.location_on_outlined, color: signal),
                        SizedBox(width: 8),
                        Text(
                          '대구 · 반월당',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      '01  역을 선택하고 타워를 건설하세요.\n02  노선 양 끝에서 오는 감염체를 저지하세요.\n03  30초 뒤 등장하는 보스를 처치하세요.',
                      style: TextStyle(color: mist, height: 2),
                    ),
                    const SizedBox(height: 18),
                    const Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ResourceChip(icon: Icons.toll, value: '건설 30'),
                        ResourceChip(icon: Icons.grid_view, value: '역당 1기'),
                        ResourceChip(
                          icon: Icons.shield_outlined,
                          value: '최대 12기',
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => MapScreen(progress: progress),
                            ),
                          );
                          if (mounted) setState(() {});
                        },
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('방어선 진입'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '현재 모든 스테이지는 대구 시험 지도를 사용합니다.',
                      style: TextStyle(color: mist, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const Eyebrow('작전 진행도'),
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 40,
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 90,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemBuilder: (context, index) {
                  final number = first + index;
                  final current = number == progress.stage;
                  final cleared = number < progress.stage;
                  return Semantics(
                    label:
                        '스테이지 $number ${current
                            ? '현재 작전'
                            : cleared
                            ? '완료'
                            : '잠김'}',
                    child: Container(
                      decoration: BoxDecoration(
                        color: current ? signal : panel,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: current ? signal : line),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            number.toString().padLeft(2, '0'),
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: current ? ink : mist,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Icon(
                            current
                                ? Icons.my_location
                                : cleared
                                ? Icons.check
                                : Icons.lock_outline,
                            size: 13,
                            color: current ? ink : mist,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              const Text(
                '현재 작전만 도전할 수 있습니다.',
                style: TextStyle(color: mist, fontSize: 12),
              ),
            ],
          ),
        ),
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
    appBar: AppBar(
      title: const Text('타워 무기고'),
      actions: [
        ResourceChip(icon: Icons.toll, value: '${widget.progress.coins}'),
        const SizedBox(width: 16),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            const Eyebrow('ARSENAL / DEFENSE SYSTEMS'),
            const SizedBox(height: 12),
            const Text(
              '방어선을 더 단단하게.',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            const Text(
              '강화한 레벨은 건설 타워의 공격력에 적용됩니다.\n특수 타워의 고유 효과는 개발 중입니다.',
              style: TextStyle(color: mist, height: 1.6),
            ),
            const SizedBox(height: 24),
            for (final name in towerNames)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Builder(
                  builder: (context) {
                    final level = widget.progress.levels[name];
                    final cost = level == null
                        ? widget.progress.unlockCost
                        : widget.progress.upgradeCost(name);
                    return GamePanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: ink,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  towerIcon(name),
                                  size: 30,
                                  color: level == null ? mist : signal,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 18,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      level == null
                                          ? '미해금'
                                          : '${towerRole(name)} · Lv.$level',
                                      style: const TextStyle(
                                        color: mist,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              for (var i = 0; i < 10; i++)
                                Expanded(
                                  child: Container(
                                    height: 4,
                                    margin: const EdgeInsets.only(right: 3),
                                    color: i < (level ?? 0) ? signal : line,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed:
                                  widget.progress.coins < cost || level == 10
                                  ? null
                                  : () => setState(() {
                                      level == null
                                          ? widget.progress.unlock(name)
                                          : widget.progress.upgrade(name);
                                    }),
                              child: Text(
                                level == 10
                                    ? '최대 레벨 달성'
                                    : '${level == null ? '해금' : '강화'} · $cost 코인',
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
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
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            const Eyebrow('SYSTEM'),
            const SizedBox(height: 18),
            GamePanel(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('사운드'),
                subtitle: const Text('사운드 추가 예정'),
                value: widget.progress.sound,
                onChanged: null,
              ),
            ),
            const SizedBox(height: 14),
            const GamePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('개발 버전', style: TextStyle(fontWeight: FontWeight.w800)),
                  SizedBox(height: 10),
                  Text(
                    '진행 상황은 앱 종료 시 초기화됩니다.\n현재 대구 지도에서 방어 작전을 플레이할 수 있습니다.',
                    style: TextStyle(color: mist, height: 1.7),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.progress});
  final Progression progress;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with WidgetsBindingObserver {
  bool paused = false;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) {
      setState(() => paused = true);
    }
  }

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
    WidgetsBinding.instance.addObserver(this);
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
          if (!paused) battle!.update(dt);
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
    WidgetsBinding.instance.removeObserver(this);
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
      return Scaffold(
        appBar: AppBar(title: const Text('방어선 연결')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.signal_wifi_connected_no_internet_4,
                  color: danger,
                  size: 44,
                ),
                const SizedBox(height: 20),
                const Text('작전 지도를 불러오지 못했습니다.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    setState(() => error = null);
                    loadMap();
                  },
                  child: const Text('다시 연결'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (data == null || game == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('방어선 연결')),
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: signal),
              SizedBox(height: 20),
              Eyebrow('작전 지도 수신 중'),
            ],
          ),
        ),
      );
    }
    final stations = data['stations'] as Map<String, dynamic>;
    final ids = stations.keys.toList()..sort();
    final info = stations[selected] as Map<String, dynamic>;
    final b = battle!;
    final ended = b.status != 'playing';
    final canBuild =
        !paused &&
        !ended &&
        !placements.containsKey(selected) &&
        placements.length < 12 &&
        b.coins >= 30;
    final buildLabel = placements.containsKey(selected)
        ? '${placements[selected]} 배치 완료'
        : placements.length >= 12
        ? '배치 한도 도달 · 12 / 12'
        : b.coins < 30
        ? '건설 코인 부족 · 30 필요'
        : '이 역에 건설 · 30 코인';
    return Scaffold(
      appBar: AppBar(
        title: const Text('반월당 방어선'),
        actions: [
          ResourceChip(icon: Icons.toll_rounded, value: '${b.coins}'),
          IconButton(
            onPressed: ended ? null : () => setState(() => paused = !paused),
            tooltip: paused ? '전투 재개' : '일시정지',
            icon: Icon(paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: line)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Eyebrow('목표역 내구도', color: mist),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                for (var i = 0; i < 5; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 5),
                                    child: Icon(
                                      Icons.shield_rounded,
                                      size: 19,
                                      color: i < b.lives ? signal : line,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Eyebrow(
                            b.bossSpawned ? 'BOSS WAVE' : '보스 출현까지',
                            color: b.bossSpawned ? danger : mist,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            b.bossSpawned
                                ? '보스 저지'
                                : '00:${math.max(0, (b.duration - b.elapsed).ceil()).toString().padLeft(2, '0')}',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: b.bossSpawned ? danger : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: (b.elapsed / b.duration).clamp(0, 1),
                      minHeight: 3,
                      color: b.bossSpawned ? danger : signal,
                      backgroundColor: line,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide =
                      constraints.maxWidth >= 850 ||
                      (constraints.maxWidth >= 600 &&
                          constraints.maxHeight < 420);
                  final map = Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 6, 0),
                        child: Row(
                          children: [
                            const Icon(Icons.sensors, size: 14, color: signal),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '감염체 ${b.zombies.length}  ·  타워 ${placements.length}/12',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: mist,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  transform.value = Matrix4.identity(),
                              tooltip: '지도 위치 초기화',
                              icon: const Icon(
                                Icons.center_focus_strong,
                                size: 19,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ClipRect(
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: InteractiveViewer(
                                  transformationController: transform,
                                  minScale: 1,
                                  maxScale: 6,
                                  boundaryMargin: const EdgeInsets.all(80),
                                  child: Center(
                                    child: AspectRatio(
                                      aspectRatio: 1200 / 820,
                                      child: LayoutBuilder(
                                        builder: (context, box) =>
                                            GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTapUp: paused || ended
                                                  ? null
                                                  : (event) => selectAt(
                                                      Offset(
                                                        event.localPosition.dx *
                                                            1200 /
                                                            box.maxWidth,
                                                        event.localPosition.dy *
                                                            820 /
                                                            box.maxHeight,
                                                      ),
                                                    ),
                                              child: GameWidget(game: game!),
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (paused || ended)
                                Positioned.fill(
                                  child: ColoredBox(
                                    color: ink.withValues(alpha: .9),
                                    child: Center(
                                      child: SingleChildScrollView(
                                        padding: const EdgeInsets.all(20),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              ended
                                                  ? b.status == 'won'
                                                        ? Icons.verified_rounded
                                                        : Icons.gpp_bad_rounded
                                                  : Icons.pause_circle_outline,
                                              size: 42,
                                              color: b.status == 'lost'
                                                  ? danger
                                                  : signal,
                                            ),
                                            const SizedBox(height: 10),
                                            Text(
                                              ended
                                                  ? b.status == 'won'
                                                        ? '방어 성공'
                                                        : '방어선 붕괴'
                                                  : '작전 일시정지',
                                              style: const TextStyle(
                                                fontSize: 26,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              ended
                                                  ? b.message
                                                  : '준비가 되면 방어를 이어가세요.',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: mist,
                                                fontSize: 12,
                                              ),
                                            ),
                                            const SizedBox(height: 14),
                                            FilledButton(
                                              onPressed: ended
                                                  ? () =>
                                                        Navigator.of(context)
                                                            .pop()
                                                  : () => setState(
                                                      () => paused = false,
                                                    ),
                                              child: Text(
                                                ended
                                                    ? b.status == 'won'
                                                          ? '다음 작전 준비'
                                                          : '재도전 준비'
                                                    : '전투 재개',
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 38,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          children: [
                            for (final type in [
                              '전체',
                              '지하',
                              '지상',
                              '고가',
                              '혼합',
                              '미확인',
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  visualDensity: VisualDensity.compact,
                                  labelStyle: const TextStyle(fontSize: 10),
                                  label: Text(type),
                                  selected: filter == type,
                                  onSelected: (_) =>
                                      setState(() => filter = type),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 5),
                        child: Text(
                          '두 손가락으로 확대 · 역을 눌러 배치  |  © OpenStreetMap contributors',
                          style: TextStyle(fontSize: 9, color: mist),
                        ),
                      ),
                    ],
                  );
                  final controls = Container(
                    decoration: const BoxDecoration(
                      color: panel,
                      border: Border(
                        top: BorderSide(color: line),
                        left: BorderSide(color: line),
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(9),
                                      decoration: BoxDecoration(
                                        color: ink,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.location_on_outlined,
                                        color: signal,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            selected,
                                            style: const TextStyle(
                                              fontSize: 22,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          Text(
                                            '${(info['lines'] as List).join(' · ')}${selected == '반월당' ? ' · 방어 목표' : ''}',
                                            style: const TextStyle(
                                              color: mist,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      tooltip: '다른 역 선택',
                                      icon: const Icon(Icons.list_alt),
                                      initialValue: selected,
                                      itemBuilder: (_) => [
                                        for (final id in ids)
                                          PopupMenuItem(
                                            value: id,
                                            child: Text(id),
                                          ),
                                      ],
                                      onSelected: (id) =>
                                          setState(() => selected = id),
                                    ),
                                  ],
                                ),
                                if (selected == '반월당')
                                  const Padding(
                                    padding: EdgeInsets.only(top: 8),
                                    child: Text(
                                      '목표역 타워의 공격력은 일반역의 30%입니다.',
                                      style: TextStyle(
                                        color: danger,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    const Expanded(child: Eyebrow('배치할 타워')),
                                    Text(
                                      '${towers.length}종 사용 가능',
                                      style: const TextStyle(
                                        color: mist,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 88,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: towers.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 8),
                                    itemBuilder: (context, index) {
                                      final name = towers[index];
                                      final chosen = tower == name;
                                      return Semantics(
                                        selected: chosen,
                                        button: true,
                                        label:
                                            '$name 레벨 ${widget.progress.levels[name]}',
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          onTap: () =>
                                              setState(() => tower = name),
                                          child: Container(
                                            width: 115,
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: chosen
                                                  ? signal.withValues(
                                                      alpha: .08,
                                                    )
                                                  : ink,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: chosen ? signal : line,
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Icon(
                                                      towerIcon(name),
                                                      color: chosen
                                                          ? signal
                                                          : mist,
                                                      size: 24,
                                                    ),
                                                    const Spacer(),
                                                    Text(
                                                      'Lv.${widget.progress.levels[name]}',
                                                      style: const TextStyle(
                                                        color: mist,
                                                        fontSize: 10,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const Spacer(),
                                                Text(
                                                  name,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  '${towerRole(tower)} · 연결된 선로의 적을 공격',
                                  style: const TextStyle(
                                    color: mist,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  b.message,
                                  style: const TextStyle(
                                    color: mist,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: canBuild
                                  ? () =>
                                        setState(() => b.place(selected, tower))
                                  : null,
                              icon: Icon(
                                placements.containsKey(selected)
                                    ? Icons.check
                                    : Icons.add,
                              ),
                              label: Text(
                                buildLabel,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                  return wide
                      ? Row(
                          children: [
                            Expanded(child: map),
                            SizedBox(width: 340, child: controls),
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(flex: 6, child: map),
                            Expanded(flex: 5, child: controls),
                          ],
                        );
                },
              ),
            ),
          ],
        ),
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

  late final Map<String, Offset> points = {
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
    canvas.drawColor(ink, BlendMode.src);
    for (var x = 0.0; x < 1200; x += 50) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, 820),
        Paint()..color = const Color(0xff13232a),
      );
    }
    for (var y = 0.0; y < 820; y += 50) {
      canvas.drawLine(
        Offset(0, y),
        Offset(1200, y),
        Paint()..color = const Color(0xff13232a),
      );
    }
    canvas.save();
    canvas.translate(70, 105);
    canvas.transform(Matrix4.skewX(-math.atan(.16 / .72)).storage);
    canvas.scale(1, .72);
    canvas.drawImageRect(
      terrain,
      Rect.fromLTWH(0, 0, terrain.width.toDouble(), terrain.height.toDouble()),
      const Rect.fromLTWH(0, 0, 1200, 820),
      Paint()
        ..colorFilter = const ColorFilter.mode(
          Color(0xff354e59),
          BlendMode.modulate,
        )
        ..color = const Color(0x99ffffff),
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
        a + const Offset(0, 3),
        b + const Offset(0, 3),
        Paint()
          ..color = ink
          ..strokeWidth = active ? 12 : 5
          ..strokeCap = StrokeCap.round,
      );
      if (active) {
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = (colors[type] ?? mist).withValues(alpha: .12)
            ..strokeWidth = 12,
        );
      }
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
    Offset zombiePoint(Zombie zombie) {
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
      return Offset.lerp(
        a,
        b,
        length <= 0 ? 0 : (zombie.progress / length).clamp(0, 1),
      )!;
    }

    for (final origin in battle.origins) {
      final p = positions[origin]!;
      final triangle = Path()
        ..moveTo(p.dx, p.dy - 27)
        ..lineTo(p.dx - 7, p.dy - 39)
        ..lineTo(p.dx + 7, p.dy - 39)
        ..close();
      canvas.drawPath(triangle, Paint()..color = danger);
    }
    for (final zombie in battle.zombies) {
      final p = zombiePoint(zombie);
      final body = zombie.boss ? danger : const Color(0xff93be99);
      final scale = zombie.boss ? 1.7 : 1.0;
      final stride = math.sin(battle.elapsed * 10 + zombie.path.length) * 2;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.scale(scale);
      canvas.drawOval(
        const Rect.fromLTWH(-9, -1, 18, 7),
        Paint()..color = const Color(0x99000000),
      );
      final limb = Paint()
        ..color = body
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(-3, -3), Offset(-4 - stride, 3), limb);
      canvas.drawLine(const Offset(3, -3), Offset(4 + stride, 3), limb);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-6, -15, 12, 13),
          const Radius.circular(3),
        ),
        Paint()..color = body,
      );
      canvas.drawLine(const Offset(-5, -12), Offset(-10, -8 + stride), limb);
      canvas.drawLine(const Offset(5, -12), Offset(10, -8 - stride), limb);
      canvas.drawCircle(const Offset(0, -20), 5, Paint()..color = body);
      canvas.drawRect(const Rect.fromLTWH(-3, -22, 2, 2), Paint()..color = ink);
      canvas.drawRect(const Rect.fromLTWH(1, -22, 2, 2), Paint()..color = ink);
      canvas.drawRect(
        const Rect.fromLTWH(-10, -31, 20, 3),
        Paint()..color = ink,
      );
      canvas.drawRect(
        Rect.fromLTWH(
          -10,
          -31,
          20 * (zombie.hp / (zombie.boss ? 24 : 2)).clamp(0, 1),
          3,
        ),
        Paint()..color = body,
      );
      canvas.restore();
    }
    for (final shot in battle.shots) {
      final a = positions[shot.station]!;
      final b = zombiePoint(shot.target);
      canvas.drawLine(
        a + const Offset(0, -10),
        b + const Offset(0, -10),
        Paint()
          ..color = signal.withValues(alpha: (shot.remaining / .22).clamp(0, 1))
          ..strokeWidth = 2,
      );
      canvas.drawCircle(
        b + const Offset(0, -10),
        8 * (1 - shot.remaining / .22) + 3,
        Paint()
          ..color = signal
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    for (final entry in positions.entries) {
      final station = network['stations'][entry.key];
      final important = entry.key == selected() || entry.key == '반월당';
      final p = entry.value;
      if (entry.key == '반월당') {
        final pulse = 22 + math.sin(battle.elapsed * 3) * 3;
        canvas.drawCircle(
          p,
          pulse,
          Paint()..color = signal.withValues(alpha: .08),
        );
        canvas.drawCircle(
          p,
          pulse,
          Paint()
            ..color = signal.withValues(alpha: .6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
      if (entry.key == selected()) {
        canvas.drawCircle(
          p,
          17,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      canvas.drawCircle(p, important ? 7 : 4.5, Paint()..color = ink);
      canvas.drawCircle(
        p,
        important ? 7 : 4.5,
        Paint()
          ..color = important ? signal : mist
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      final placed = placements[entry.key];
      if (placed != null) {
        canvas.drawOval(
          Rect.fromCenter(
            center: p + const Offset(0, 4),
            width: 24,
            height: 10,
          ),
          Paint()..color = const Color(0xaa000000),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: p, width: 22, height: 14),
            const Radius.circular(3),
          ),
          Paint()..color = const Color(0xff405e63),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: p + const Offset(0, -6),
              width: 17,
              height: 14,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = const Color(0xff8dbca8),
        );
        if (placed == '산탄 포대') {
          for (final x in [-4.0, 0.0, 4.0]) {
            canvas.drawLine(
              p + Offset(x, -9),
              p + Offset(x, -20),
              Paint()
                ..color = signal
                ..strokeWidth = 3,
            );
          }
        } else if (placed == '경비 초소' || placed == '관통 포대') {
          canvas.drawLine(
            p + const Offset(0, -8),
            p + const Offset(10, -20),
            Paint()
              ..color = signal
              ..strokeWidth = placed == '관통 포대' ? 5 : 3,
          );
        } else {
          canvas.drawLine(
            p + const Offset(0, -8),
            p + const Offset(0, -23),
            Paint()
              ..color = signal
              ..strokeWidth = 3,
          );
          canvas.drawCircle(
            p + const Offset(0, -23),
            5,
            Paint()
              ..color = signal
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
      }
      if (important ||
          station['degree'] == 1 ||
          placements.containsKey(entry.key)) {
        final painter = TextPainter(
          text: TextSpan(
            text: placements.containsKey(entry.key)
                ? '${entry.key} · Lv.${battle.towerLevels[placements[entry.key]] ?? 1}'
                : entry.key,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final labelAt = entry.value + Offset(10, placed != null ? 10 : -20);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              labelAt.dx - 4,
              labelAt.dy - 2,
              painter.width + 8,
              painter.height + 4,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = const Color(0xdd0b1116),
        );
        painter.paint(canvas, labelAt);
      }
    }
    canvas.restore();
  }
}
