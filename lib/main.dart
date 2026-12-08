import 'dart:convert';
import 'dart:async';

import 'progression.dart';
import 'ui/game_style.dart';
import 'ui/global_banner.dart';

import 'battle.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';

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
    body: Stack(
      fit: StackFit.expand,
      children: [
        StageBackdrop(stage: progress.stage, darken: .3),
        SafeArea(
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
              const SizedBox(height: 30),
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
              const SizedBox(height: 205),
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
      ],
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
        const SizedBox(width: 6),
        const Tooltip(
          message: '타워 보급 수',
          child: ResourceChip(
            icon: Icons.precision_manufacturing_outlined,
            value: '10/10',
          ),
        ),
        IconButton(
          onPressed: () => open(SettingsScreen(progress: widget.progress)),
          tooltip: '설정',
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    ),
    body: Stack(
      fit: StackFit.expand,
      children: [
        StageBackdrop(stage: widget.progress.stage, darken: .48),
        Center(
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
            SizedBox(
              height: 220,
              child: StageBackdrop(
                stage: widget.progress.stage,
                borderRadius: BorderRadius.circular(12),
                darken: .12,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Eyebrow('LIVE ROUTE / ${stageEnvironment(widget.progress.stage).railType}'),
                      const SizedBox(height: 8),
                      const Text(
                        '마지막 열차가\n방어선을 향해 들어온다',
                        style: TextStyle(
                          fontSize: 23,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(color: Colors.black87, blurRadius: 12)],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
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
            Semantics(
              button: true,
              label: '타워 무기고 열기',
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => open(UpgradeScreen(progress: widget.progress)),
                  child: GamePanel(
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
                                style: const TextStyle(
                                  color: mist,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward, color: mist),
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
      ],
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
  late final PageController _pageController = PageController(
    initialPage: (progress.stage - 1) % 40,
  );
  late int _visibleStage = progress.stage;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Eyebrow('CAMPAIGN / ${titles[tier]}'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '방어 작전 ${_visibleStage.toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      '${(_visibleStage - first + 1).toString().padLeft(2, '0')} / 40',
                      style: const TextStyle(
                        color: mist,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: 40,
                    onPageChanged: (index) =>
                        setState(() => _visibleStage = first + index),
                    itemBuilder: (context, index) {
                      final number = first + index;
                      final available = number == progress.stage;
                      return _StageOperationCard(
                        stage: number,
                        currentStage: progress.stage,
                        available: available,
                        completed: number < progress.stage,
                        onEnter: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => MapScreen(progress: progress),
                            ),
                          );
                          if (mounted) {
                            setState(() {
                              _visibleStage = progress.stage;
                              if (_pageController.hasClients) {
                                _pageController.jumpToPage(
                                  (progress.stage - 1) % 40,
                                );
                              }
                            });
                          }
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.swipe_rounded, size: 17, color: signal),
                    SizedBox(width: 8),
                    Text(
                      '좌우로 밀어 작전을 이동하세요',
                      style: TextStyle(color: mist, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StageOperationCard extends StatelessWidget {
  const _StageOperationCard({
    required this.stage,
    required this.currentStage,
    required this.available,
    required this.completed,
    required this.onEnter,
  });

  final int stage;
  final int currentStage;
  final bool available;
  final bool completed;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final environment = stageEnvironment(stage);
    final mission = stageMission(stage);
    const difficultyNames = ['노멀', '중급', '고급', '하드코어'];
    final campaign = stageCampaign(stage);
    final sectorStart = ((stage - 1) ~/ 10) * 10 + 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            StageBackdrop(
              stage: stage,
              darken: available ? .15 : .48,
            ),
            Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: available ? signal.withValues(alpha: .75) : line,
                  width: available ? 1.5 : 1,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: available ? signal : mist,
                          size: 19,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            '${environment.location}  ·  ${environment.railType}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: available
                                ? signal.withValues(alpha: .16)
                                : Colors.black45,
                            border: Border.all(
                              color: available ? signal : line,
                            ),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            completed
                                ? 'CLEAR'
                                : available
                                ? 'READY'
                                : 'LOCKED',
                            style: TextStyle(
                              color: available ? signal : mist,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text(
                          '구역 ${stageSector(stage)} / 4',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Row(
                            children: [
                              for (var step = 0; step < 10; step++)
                                Expanded(
                                  child: Container(
                                    height: 3,
                                    margin: const EdgeInsets.only(right: 3),
                                    decoration: BoxDecoration(
                                      color: sectorStart + step <= currentStage
                                          ? signal
                                          : line.withValues(alpha: .9),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          '${stageSectorStep(stage).toString().padLeft(2, '0')} / 10',
                          style: const TextStyle(
                            color: mist,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Eyebrow(
                      'CAMPAIGN $campaign / ${difficultyNames[campaign - 1]}  ·  OPERATION ${stage.toString().padLeft(2, '0')}',
                      color: available ? signal : mist,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      mission.name,
                      style: const TextStyle(
                        fontSize: 30,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.2,
                        shadows: [Shadow(color: Colors.black87, blurRadius: 14)],
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      environment.name,
                      style: const TextStyle(
                        color: signal,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .5,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      mission.objective,
                      style: const TextStyle(
                        color: Color(0xffd2dcdd),
                        fontSize: 13,
                        height: 1.5,
                        shadows: [Shadow(color: Colors.black87, blurRadius: 10)],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: const [
                        ResourceChip(icon: Icons.toll, value: '건설 30'),
                        ResourceChip(icon: Icons.grid_view, value: '역당 1기'),
                        ResourceChip(icon: Icons.shield_outlined, value: '최대 12기'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: available ? onEnter : null,
                        icon: Icon(
                          available
                              ? Icons.play_arrow_rounded
                              : completed
                              ? Icons.verified_rounded
                              : Icons.lock_outline_rounded,
                        ),
                        label: Text(
                          available
                              ? '방어선 진입'
                              : completed
                              ? '작전 완료'
                              : '현재 작전을 클리어하면 열립니다',
                        ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      '배경 시안 · 전투 경로는 현재 대구 시험 지도를 사용합니다.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .72),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransparentTowerImage extends StatefulWidget {
  const _TransparentTowerImage({
    required this.assetPath,
    required this.width,
    required this.height,
  });

  final String assetPath;
  final double width;
  final double height;

  @override
  State<_TransparentTowerImage> createState() => _TransparentTowerImageState();
}

class _TransparentTowerImageState extends State<_TransparentTowerImage> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _TransparentTowerImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetPath != widget.assetPath) {
      _image?.dispose();
      _image = null;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final data = await rootBundle.load(widget.assetPath);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final source = (await codec.getNextFrame()).image;
      codec.dispose();

      final pixelsData = await source.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (pixelsData == null) {
        source.dispose();
        return;
      }
      final pixels = Uint8List.fromList(
        pixelsData.buffer.asUint8List(
          pixelsData.offsetInBytes,
          pixelsData.lengthInBytes,
        ),
      );
      final width = source.width;
      final height = source.height;
      final background = Uint8List(width * height);
      final queue = <int>[];

      bool isBackgroundPixel(int index) {
        final offset = index * 4;
        return pixels[offset + 3] > 0 &&
            pixels[offset] <= 28 &&
            pixels[offset + 1] <= 28 &&
            pixels[offset + 2] <= 28;
      }

      void addBackgroundPixel(int index) {
        if (background[index] == 0 && isBackgroundPixel(index)) {
          background[index] = 1;
          queue.add(index);
        }
      }

      for (var x = 0; x < width; x++) {
        addBackgroundPixel(x);
        addBackgroundPixel((height - 1) * width + x);
      }
      for (var y = 0; y < height; y++) {
        addBackgroundPixel(y * width);
        addBackgroundPixel(y * width + width - 1);
      }

      for (var cursor = 0; cursor < queue.length; cursor++) {
        final index = queue[cursor];
        final x = index % width;
        final y = index ~/ width;
        if (x > 0) addBackgroundPixel(index - 1);
        if (x + 1 < width) addBackgroundPixel(index + 1);
        if (y > 0) addBackgroundPixel(index - width);
        if (y + 1 < height) addBackgroundPixel(index + width);
      }

      for (var index = 0; index < background.length; index++) {
        if (background[index] == 1) {
          pixels[index * 4 + 3] = 0;
        }
      }

      ui.decodeImageFromPixels(
        pixels,
        width,
        height,
        ui.PixelFormat.rgba8888,
        (transparentImage) {
          source.dispose();
          if (!mounted) {
            transparentImage.dispose();
            return;
          }
          setState(() => _image = transparentImage);
        },
      );
    } catch (_) {
      // Keep the arsenal layout intact if an image cannot be decoded.
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawImage(
    image: _image,
    width: widget.width,
    height: widget.height,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.high,
  );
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
    body: Stack(
      fit: StackFit.expand,
      children: [
        StageBackdrop(stage: widget.progress.stage, darken: .88),
        Center(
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
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: ink,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: _TransparentTowerImage(
                                  assetPath: towerAssetPath(name),
                                  width: 52,
                                  height: 52,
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
    body: Stack(
      fit: StackFit.expand,
      children: [
        StageBackdrop(stage: widget.progress.stage, darken: .9),
        Center(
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
  Map<String, ui.Image> towerImages = {};
  Map<String, ui.Image> zombieImages = {};
  Object? error;
  String selected = '반월당';
  String tower = towerNames.first;
  Timer? ticker;
  final watch = Stopwatch();
  int lastTick = 0;
  bool rewarded = false;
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
    final loadedTowerImages = <String, ui.Image>{};
    final loadedZombieImages = <String, ui.Image>{};
    ui.Image? loadedTerrain;
    try {
      final raw = await rootBundle.loadString('design/daegu-stations.json');
      final landmarks = jsonDecode(
        await rootBundle.loadString('prototype/landmarks.json'),
      ) as List;
      final bytes = await rootBundle.load('prototype/daegu-terrain.png');
      final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
      final image = (await codec.getNextFrame()).image;
      loadedTerrain = image;
      codec.dispose();
      for (final name in towerNames) {
        final towerBytes = await rootBundle.load(towerAssetPath(name));
        final towerCodec = await ui.instantiateImageCodec(
          towerBytes.buffer.asUint8List(),
        );
        loadedTowerImages[name] = (await towerCodec.getNextFrame()).image;
        towerCodec.dispose();
      }
      for (final kind in ['commuter', 'crawler', 'boss']) {
        final zombieBytes = await rootBundle.load(zombieAssetPath(kind));
        final zombieCodec = await ui.instantiateImageCodec(
          zombieBytes.buffer.asUint8List(),
        );
        loadedZombieImages[kind] = (await zombieCodec.getNextFrame()).image;
        zombieCodec.dispose();
      }
      if (!mounted) {
        loadedTerrain.dispose();
        for (final towerImage in loadedTowerImages.values) {
          towerImage.dispose();
        }
        for (final zombieImage in loadedZombieImages.values) {
          zombieImage.dispose();
        }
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
        towerImages = loadedTowerImages;
        zombieImages = loadedZombieImages;
        game = DaeguGame(
          data,
          image,
          landmarks,
          () => selected,
          battle!,
          towerImages,
          zombieImages,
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
      loadedTerrain?.dispose();
      for (final towerImage in loadedTowerImages.values) {
        towerImage.dispose();
      }
      for (final zombieImage in loadedZombieImages.values) {
        zombieImage.dispose();
      }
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
    for (final towerImage in towerImages.values) {
      towerImage.dispose();
    }
    for (final zombieImage in zombieImages.values) {
      zombieImage.dispose();
    }
    super.dispose();
  }

  void selectAt(Offset point) {
    final station = game?.stationAt(point);
    if (station == null || paused || battle?.status != 'playing') return;
    setState(() => selected = station);
    showStationSheet();
  }

  Future<void> showStationSheet() async {
    final size = MediaQuery.sizeOf(context);
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .62),
      builder: (context) => StatefulBuilder(
        builder: (context, modalSetState) => Dialog(
          backgroundColor: panel,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: line),
          ),
          child: SizedBox(
            width: math.min(size.width - 48, 520),
            height: math.min(size.height * .68, 560),
            child: stationControls(context, modalSetState),
          ),
        ),
      ),
    );
  }

  Widget stationControls(BuildContext context, StateSetter modalSetState) {
    final stations = network!['stations'] as Map<String, dynamic>;
    final ids = stations.keys.toList()..sort();
    final info = stations[selected] as Map<String, dynamic>;
    final b = battle!;
    final ended = b.status != 'playing';
    final canBuild = !paused && !ended && !placements.containsKey(selected) && placements.length < 12 && b.coins >= 30;
    final buildLabel = placements.containsKey(selected)
        ? '${placements[selected]} 배치 완료'
        : placements.length >= 12 ? '배치 한도 도달 · 12 / 12'
        : b.coins < 30 ? '건설 코인 부족 · 30 필요' : '이 역에 건설 · 30 코인';
    return Container(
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
                        onSelected: (id) {
                          setState(() => selected = id);
                          modalSetState(() {});
                        },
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
                            onTap: () {
                              setState(() => tower = name);
                              modalSetState(() {});
                            },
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
                                      _TransparentTowerImage(
                                        assetPath: towerAssetPath(name),
                                        width: 42,
                                        height: 40,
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
                    '${towerRole(tower)} · 사거리 내 선로 구간 공격',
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
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canBuild
                    ? () {
                        final placed = b.place(selected, tower);
                        if (placed) {
                          setState(() {});
                          Navigator.of(context).pop();
                        }
                      }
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
    final b = battle!;
    final ended = b.status != 'playing';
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
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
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
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                for (var i = 0; i < 5; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 3),
                                    child: Icon(
                                      Icons.shield_rounded,
                                      size: 16,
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
                          const SizedBox(height: 1),
                          Text(
                            b.bossSpawned
                                ? '보스 저지'
                                : '00:${math.max(0, (b.duration - b.elapsed).ceil()).toString().padLeft(2, '0')}',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: b.bossSpawned ? danger : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: (b.elapsed / b.duration).clamp(0, 1),
                      minHeight: 2,
                      color: b.bossSpawned ? danger : signal,
                      backgroundColor: line,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Builder(
                builder: (context) {
                  final map = Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 2, 6, 0),
                        child: Row(
                          children: [
                            const Icon(Icons.sensors, size: 14, color: signal),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '감염체 ${b.zombies.length}  ·  타워 ${placements.length}/12',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: mist,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
                              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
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
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 5),
                        child: Text(
                          '역을 눌러 선택 · 두 손가락으로 확대  |  © OpenStreetMap contributors',
                          style: TextStyle(fontSize: 9, color: mist),
                        ),
                      ),
                    ],
                  );
                  return map;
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
    this.battle,
    this.towerImages,
    this.zombieImages,
  );
  final Map<String, dynamic> network;
  final ui.Image terrain;
  final List landmarks;
  final String Function() selected;
  Battle battle;
  final Map<String, ui.Image> towerImages;
  final Map<String, ui.Image> zombieImages;
  Map<String, String> get placements => battle.placements;
  static const colors = {
    'underground': Color(0xffb293ff),
    'surface': Color(0xff65e8af),
    'elevated': Color(0xffffbc67),
    'unknown': Color(0xff8c9cae),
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
    canvas.drawColor(const Color(0xff1b2a2e), BlendMode.src);
    for (var x = 0.0; x < 1200; x += 100) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, 820),
        Paint()
          ..color = const Color(0x263b5558)
          ..strokeWidth = 1,
      );
    }
    for (var y = 0.0; y < 820; y += 100) {
      canvas.drawLine(
        Offset(0, y),
        Offset(1200, y),
        Paint()
          ..color = const Color(0x263b5558)
          ..strokeWidth = 1,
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
          Color(0xff52696a),
          BlendMode.screen,
        )
        ..color = const Color(0xeaffffff),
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
    void drawLine(Offset a, Offset b, String type) {
      final baseColor = colors[type] ?? colors['unknown']!;
      final alpha = type == 'underground' ? .38 : type == 'unknown' ? .7 : 1.0;
      final width = type == 'underground' ? 6.0 : 7.5;
      canvas.drawLine(
        a + const Offset(0, 4),
        b + const Offset(0, 4),
        Paint()
          ..color = const Color(0xaa03090c)
          ..strokeWidth = width + 10
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = baseColor.withValues(alpha: alpha * .2)
          ..strokeWidth = width + 12
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = baseColor.withValues(alpha: alpha)
          ..strokeWidth = width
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
        if (type == 'mixed') {
          final middle = Offset.lerp(a, b, .5)!;
          final sections = profile['game_sections'] as List;
          drawLine(a, middle, sections[0]['type'] as String);
          drawLine(middle, b, sections[1]['type'] as String);
          canvas.drawCircle(
            middle,
            4,
            Paint()..color = Colors.white.withValues(alpha: .9),
          );
        } else {
          drawLine(a, b, type);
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
      if (battle.isHidden(zombie)) continue;
      final p = zombiePoint(zombie);
      final body = zombie.boss ? danger : const Color(0xff93be99);
      final scale = zombie.boss ? 1.7 : 1.0;
      final phase = battle.elapsed * (zombie.crawler ? 15 : 10) +
          zombie.path.length * 1.7;
      final stride = math.sin(phase) * 2;
      final bob = math.sin(phase * 2).abs() * (zombie.boss ? 1.2 : 2.4);
      final lean = math.sin(phase) * (zombie.crawler ? .07 : .035);
      final sprite = zombieImages[
        zombie.boss ? 'boss' : zombie.crawler ? 'crawler' : 'commuter'
      ];
      canvas.drawOval(
        Rect.fromCenter(
          center: p + Offset(0, 3),
          width: 16 + math.sin(phase).abs() * 4,
          height: 5,
        ),
        Paint()..color = mist.withValues(alpha: .13),
      );
      canvas.save();
      canvas.translate(p.dx, p.dy - bob);
      canvas.rotate(lean);
      canvas.scale(scale);
      canvas.drawOval(
        const Rect.fromLTWH(-9, -1, 18, 7),
        Paint()..color = const Color(0x99000000),
      );
      if (sprite != null) {
        canvas.drawImageRect(
          sprite,
          Rect.fromLTWH(0, 0, sprite.width.toDouble(), sprite.height.toDouble()),
          Rect.fromLTWH(-20, -54, 40, 54),
          Paint()..filterQuality = FilterQuality.high,
        );
      } else {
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
      }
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
      if (battle.isHidden(shot.target)) continue;
      final start = positions[shot.station]! + const Offset(0, -25);
      final end = zombiePoint(shot.target) + const Offset(0, -23);
      final delta = end - start;
      final length = delta.distance;
      final normal = length == 0 ? Offset.zero : Offset(-delta.dy / length, delta.dx / length);
      final t = shot.progress;
      final fade = (1 - t * .35).clamp(0, 1);
      final projectile = Offset.lerp(start, end, t)!;
      final muzzle = math.sin(t * math.pi).abs();
      canvas.drawCircle(
        start,
        2 + muzzle * 4,
        Paint()
          ..color = (shot.tower == '조명탄 발사대'
                  ? const Color(0xffffa34c)
                  : signal)
              .withValues(alpha: .7 * muzzle),
      );

      switch (shot.tower) {
        case '산탄 포대':
          for (var pellet = -1; pellet <= 1; pellet++) {
            final offset = normal * (pellet * 5.0);
            final point = Offset.lerp(start + offset, end + offset, t)!;
            canvas.drawLine(
              start + offset,
              point,
              Paint()
                ..color = const Color(0xffffd38c).withValues(alpha: .45 * fade)
                ..strokeWidth = 1.5
                ..strokeCap = StrokeCap.round,
            );
            canvas.drawCircle(point, 2.8, Paint()..color = const Color(0xffffe0a3));
          }
          break;
        case '전자기 교란기':
          final bolt = Path()..moveTo(start.dx, start.dy);
          for (var i = 1; i <= 7; i++) {
            final f = i / 7;
            final jitter = math.sin(i * 2.4 + battle.elapsed * 45) * 6;
            final point = Offset.lerp(start, end, f)! + normal * jitter;
            bolt.lineTo(point.dx, point.dy);
          }
          canvas.drawPath(
            bolt,
            Paint()
              ..color = const Color(0xff79e8ff).withValues(alpha: .9 * fade)
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..style = PaintingStyle.stroke,
          );
          canvas.drawCircle(projectile, 5, Paint()..color = const Color(0xffd5fbff));
          break;
        case '관통 포대':
          canvas.drawLine(
            start,
            projectile,
            Paint()
              ..color = const Color(0xffffb75f).withValues(alpha: .34 * fade)
              ..strokeWidth = 9
              ..strokeCap = StrokeCap.round,
          );
          canvas.drawLine(
            start,
            projectile,
            Paint()
              ..color = const Color(0xffffedb0).withValues(alpha: .95 * fade)
              ..strokeWidth = 2.4
              ..strokeCap = StrokeCap.round,
          );
          canvas.drawCircle(projectile, 4.5, Paint()..color = Colors.white);
          break;
        case '조명탄 발사대':
          final control = Offset.lerp(start, end, .5)! + const Offset(0, -46);
          final inverse = 1 - t;
          final point = start * (inverse * inverse) +
              control * (2 * inverse * t) +
              end * (t * t);
          final arc = Path()
            ..moveTo(start.dx, start.dy)
            ..quadraticBezierTo(control.dx, control.dy, point.dx, point.dy);
          canvas.drawPath(
            arc,
            Paint()
              ..color = const Color(0xffff9c58).withValues(alpha: .72 * fade)
              ..strokeWidth = 2
              ..style = PaintingStyle.stroke,
          );
          canvas.drawCircle(point, 6, Paint()..color = const Color(0xffffcf75));
          canvas.drawCircle(
            point,
            13,
            Paint()
              ..color = const Color(0xffffa34c).withValues(alpha: .55 * fade)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
          );
          break;
        case '신호 감시탑':
          canvas.drawLine(
            start,
            projectile,
            Paint()
              ..color = const Color(0xff8affbd).withValues(alpha: .7 * fade)
              ..strokeWidth = 1.5,
          );
          canvas.drawCircle(projectile, 4, Paint()..color = const Color(0xffd3ffe4));
          break;
        case '선로 차단기':
          canvas.drawLine(
            start,
            projectile,
            Paint()
              ..color = const Color(0xffff9a68).withValues(alpha: .7 * fade)
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round,
          );
          canvas.drawLine(
            projectile + const Offset(-5, -6),
            projectile + const Offset(5, 6),
            Paint()
              ..color = const Color(0xffffd6a0)
              ..strokeWidth = 2.5,
          );
          break;
        default:
          canvas.drawLine(
            start,
            projectile,
            Paint()
              ..color = signal.withValues(alpha: .48 * fade)
              ..strokeWidth = 2
              ..strokeCap = StrokeCap.round,
          );
          canvas.drawCircle(projectile, 3.5, Paint()..color = const Color(0xffefffa8));
          break;
      }

      if (t > .78) {
        final impact = (1 - (t - .78) / .22).clamp(0, 1);
        canvas.drawCircle(
          end,
          5 + (1 - impact) * 12,
          Paint()
            ..color = (shot.tower == '전자기 교란기' ? const Color(0xff79e8ff) : signal)
                .withValues(alpha: .7 * impact)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
    final usedLabelRects = <Rect>[];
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
            center: p + const Offset(0, 2),
            width: 38,
            height: 12,
          ),
          Paint()..color = const Color(0xaa000000),
        );
        final towerImage = towerImages[placed];
        if (towerImage != null) {
          final imageSize = Rect.fromLTWH(
            0,
            0,
            towerImage.width.toDouble(),
            towerImage.height.toDouble(),
          );
          final destination = Rect.fromLTWH(p.dx - 29, p.dy - 64, 58, 64);
          canvas.drawImageRect(
            towerImage,
            imageSize,
            destination,
            Paint()..filterQuality = FilterQuality.high,
          );
        } else {
          canvas.drawCircle(
            p + const Offset(0, -15),
            10,
            Paint()
              ..color = signal
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3,
          );
        }
      }
      if (important ||
          station['degree'] == 1 ||
          placements.containsKey(entry.key)) {
        final labelText = placements.containsKey(entry.key)
            ? '${entry.key} · Lv.${battle.towerLevels[placements[entry.key]] ?? 1}'
            : entry.key;
        final painter = TextPainter(
          text: TextSpan(
            text: labelText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final offsets = placed != null
            ? [
                const Offset(10, 10),
                Offset(-painter.width - 10, 10),
                const Offset(10, -22),
                Offset(-painter.width - 10, -22),
              ]
            : [
                const Offset(10, -22),
                Offset(-painter.width - 10, -22),
                const Offset(10, 10),
                Offset(-painter.width - 10, 10),
              ];
        var labelAt = entry.value + offsets.first;
        for (final offset in offsets) {
          final candidate = Rect.fromLTWH(
            p.dx + offset.dx - 4,
            p.dy + offset.dy - 2,
            painter.width + 8,
            painter.height + 4,
          );
          if (usedLabelRects.every((used) => !used.overlaps(candidate))) {
            labelAt = p + offset;
            usedLabelRects.add(candidate);
            break;
          }
        }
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
