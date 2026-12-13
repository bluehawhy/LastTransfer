import 'dart:convert';
import 'dart:async';

import 'progression.dart';
import 'daegu_map_geometry.dart';
import 'daegu_tile_map.dart';
import 'ui/game_style.dart';
import 'ui/global_banner.dart';

import 'battle.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flame/game.dart' hide Matrix4;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _appCommitSha = String.fromEnvironment(
  'APP_COMMIT_SHA',
  defaultValue: 'local',
);

String get _buildLabel =>
    '빌드 ${_appCommitSha.length > 7 ? _appCommitSha.substring(0, 7) : _appCommitSha}';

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
          message: '작전 중 배치할 수 있는 타워 최대 수',
          child: ResourceChip(
            icon: Icons.precision_manufacturing_outlined,
            value: '최대 12기',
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
            GamePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('개발 버전', style: TextStyle(fontWeight: FontWeight.w800)),
                  SizedBox(height: 10),
                  Text(
                    '진행 상황은 앱 종료 시 초기화됩니다.\n현재 대구 지도에서 방어 작전을 플레이할 수 있습니다.\n$_buildLabel',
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
  bool stationDialogOpen = false;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) {
      setState(() => paused = true);
    }
  }

  List<String> get towers => widget.progress.levels.keys.toList();
  Map<String, dynamic>? network;
  Map<String, ui.Image> towerImages = {};
  Map<String, ui.Image> zombieImages = {};
  ui.Image? backgroundImage;
  Object? error;
  String selected = '반월당';
  String tower = towerNames.first;
  Timer? ticker;
  final watch = Stopwatch();
  int lastTick = 0;
  bool rewarded = false;
  bool rewardDialogOpen = false;
  Battle? battle;
  DaeguMapGeometry? mapGeometry;
  Map<String, String> get placements => battle!.placements;
  final transform = TransformationController();
  final mapViewportKey = GlobalKey();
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
    ui.Image? loadedBackgroundImage;
    try {
      final raw = await rootBundle.loadString('design/daegu-stations.json');
      final railRaw = await rootBundle.loadString('${DaeguTileMap.assetRoot}/rail-geometry.json');
      final mapBytes = await rootBundle.load('${DaeguTileMap.assetRoot}/overview.webp');
      final mapCodec = await ui.instantiateImageCodec(
        mapBytes.buffer.asUint8List(),
      );
      loadedBackgroundImage = (await mapCodec.getNextFrame()).image;
      mapCodec.dispose();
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
      for (final direction in ['up', 'down', 'left']) {
        final walkBytes = await rootBundle.load(
          'assets/zombies/commuter_walk_$direction.png',
        );
        final walkCodec = await ui.instantiateImageCodec(
          walkBytes.buffer.asUint8List(),
        );
        loadedZombieImages['commuter_walk_$direction'] =
            (await walkCodec.getNextFrame()).image;
        walkCodec.dispose();
      }
      if (!mounted) {
        loadedBackgroundImage?.dispose();
        for (final towerImage in loadedTowerImages.values) {
          towerImage.dispose();
        }
        for (final zombieImage in loadedZombieImages.values) {
          zombieImage.dispose();
        }
        return;
      }
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final geometry = DaeguMapGeometry.fromNetwork(
        data, railGeometry: jsonDecode(railRaw) as Map<String, dynamic>,
      );
      setState(() {
        network = data;
        mapGeometry = geometry;
        battle = Battle(
          data,
          towerLevels: widget.progress.levels,
          onCoinsChanged: (value) => widget.progress.coins = value,
        )..coins = widget.progress.coins;
        towerImages = loadedTowerImages;
        zombieImages = loadedZombieImages;
        backgroundImage = loadedBackgroundImage;
        game = DaeguGame(
          data,
          geometry,
          loadedBackgroundImage!,
          () => selected,
          () => transform.value.getMaxScaleOnAxis(),
          _visibleMapRect,
          battle!,
          towerImages,
          zombieImages,
        );
      });
      watch.start();
      if (!widget.progress.hasSeenBattleGuide) {
        paused = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_showBattleGuide(firstRun: true));
        });
      }
      ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!mounted || battle == null) return;
        final now = watch.elapsedMilliseconds;
        final dt = (now - lastTick) / 1000;
        lastTick = now;
        var openReward = false;
        setState(() {
          if (!paused && !stationDialogOpen) battle!.update(dt);
          if (battle!.pendingBossRewards > 0 && !rewardDialogOpen) {
            rewardDialogOpen = true;
            paused = true;
            openReward = true;
          }
          if (battle!.status == 'won' && !rewarded) {
            rewarded = true;
            widget.progress.stage = math.min(160, widget.progress.stage + 1);
          }
        });
        if (openReward) _showBossRewardDialog();
      });
    } catch (e) {
      loadedBackgroundImage?.dispose();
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
    game?.tileMap.dispose();
    transform.dispose();
    for (final towerImage in towerImages.values) {
      towerImage.dispose();
    }
    for (final zombieImage in zombieImages.values) {
      zombieImage.dispose();
    }
    backgroundImage?.dispose();
    super.dispose();
  }

  ({Size viewport, Size image})? _mapLayout() {
    final box = mapViewportKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final image = applyBoxFit(
      BoxFit.contain,
      const Size(DaeguMapGeometry.mapWidth, DaeguMapGeometry.mapHeight),
      box.size,
    ).destination;
    return (viewport: box.size, image: image);
  }

  Rect _visibleMapRect() {
    final layout = _mapLayout();
    if (layout == null || layout.image.width == 0) {
      return const Rect.fromLTWH(0, 0, DaeguMapGeometry.mapWidth, DaeguMapGeometry.mapHeight);
    }
    final inset = Offset(
      (layout.viewport.width - layout.image.width) / 2,
      (layout.viewport.height - layout.image.height) / 2,
    );
    final factor = DaeguMapGeometry.mapWidth / layout.image.width;
    final a = (transform.toScene(Offset.zero) - inset) * factor;
    final b = (transform.toScene(Offset(layout.viewport.width, layout.viewport.height)) - inset) * factor;
    return Rect.fromPoints(a, b).intersect(
      const Rect.fromLTWH(0, 0, DaeguMapGeometry.mapWidth, DaeguMapGeometry.mapHeight),
    );
  }

  void _zoomTo100Meters() {
    final layout = _mapLayout();
    final point = mapGeometry?.stationPoints[selected];
    if (layout == null || point == null) return;
    final scale = (DaeguTileMap.sourceWidth * DaeguTileMap.metersPerPixel / layout.image.width)
        .clamp(1.0, 256.0).toDouble();
    final scene = Offset(
      (layout.viewport.width - layout.image.width) / 2 + point.dx * layout.image.width / DaeguMapGeometry.mapWidth,
      (layout.viewport.height - layout.image.height) / 2 + point.dy * layout.image.height / DaeguMapGeometry.mapHeight,
    );
    transform.value = Matrix4.identity()
      ..translate(layout.viewport.width / 2 - scene.dx * scale, layout.viewport.height / 2 - scene.dy * scale)
      ..scale(scale);
  }

  Widget _mapScaleBar() => AnimatedBuilder(
    animation: transform,
    builder: (context, _) {
      final layout = _mapLayout();
      if (layout == null || layout.image.width == 0) return const SizedBox.shrink();
      final metersPerScreenPixel = DaeguTileMap.metersPerPixel * DaeguTileMap.sourceWidth /
          layout.image.width / transform.value.getMaxScaleOnAxis();
      final target = metersPerScreenPixel * 100;
      final magnitude = math.pow(10, (math.log(target) / math.ln10).floor()).toDouble();
      var meters = magnitude;
      for (final factor in [1, 2, 5, 10]) {
        if (factor * magnitude <= target * 1.000001) meters = factor * magnitude;
      }
      final label = meters >= 1000 ? '${(meters / 1000).toStringAsFixed(0)} km' : '${meters.toStringAsFixed(0)} m';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        color: const Color(0xe6101720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 10, color: Colors.white)),
            Container(
              width: meters / metersPerScreenPixel, height: 5,
              decoration: const BoxDecoration(border: Border(
                bottom: BorderSide(color: Colors.white),
                left: BorderSide(color: Colors.white),
                right: BorderSide(color: Colors.white),
              )),
            ),
          ],
        ),
      );
    },
  );

  void _showMapCredits() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('지도 출처'),
        content: const SelectableText(
          'OpenFreeMap · © OpenMapTiles · Data from © OpenStreetMap contributors\n\n'
          'OpenStreetMap (ODbL)\nhttps://www.openstreetmap.org/copyright\n\n'
          'OpenMapTiles\nhttps://www.openmaptiles.org/\n\n'
          'OpenFreeMap\nhttps://openfreemap.org/\n\n'
          '배경: 2026-11-22 데이터 · 실제 역·선로 좌표 사용',
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('닫기'))],
      ),
    );
  }

  Future<void> _showBattleGuide({bool firstRun = false}) async {
    final wasPaused = paused;
    if (!firstRun && battle?.status == 'playing') {
      setState(() => paused = true);
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: !firstRun,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: Row(
          children: [
            const Icon(Icons.route_rounded, color: signal),
            const SizedBox(width: 10),
            Text(firstRun ? '첫 작전 안내' : '게임 방법'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '실시간으로 진행되는 방어 작전입니다. 준비하는 동안에는 오른쪽 위 일시정지 버튼을 눌러 멈출 수 있어요.',
                style: TextStyle(color: mist, height: 1.5),
              ),
              const SizedBox(height: 18),
              _battleGuideStep(
                1,
                '역을 눌러 선택',
                '역을 누르면 전투가 잠시 멈춥니다. 타워를 건설하거나 창을 닫으면 전투가 이어집니다.',
              ),
              const SizedBox(height: 14),
              _battleGuideStep(
                2,
                '타워를 고르고 건설',
                '사용할 타워를 선택한 뒤 30코인으로 건설하세요. 시작 코인 120으로 네 기까지 지을 수 있습니다.',
              ),
              const SizedBox(height: 14),
              _battleGuideStep(
                3,
                '반월당 방어',
                '감염체는 타워가 있는 역에서 멈춰 타워를 공격합니다. 타워가 부서지면 다시 목표역으로 이동해요. 두 손가락으로 확대하고 보스에 대비하세요.',
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: line),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: signal, size: 18),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        '한 역에 타워 한 기 · 작전당 최대 12기 · 보스 처치 제한 40초',
                        style: TextStyle(fontSize: 12, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Navigator.of(dialogContext).pop(),
              icon: Icon(
                firstRun ? Icons.play_arrow_rounded : Icons.check_rounded,
              ),
              label: Text(firstRun ? '작전 시작' : '확인'),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    widget.progress.hasSeenBattleGuide = true;
    setState(() => paused = firstRun ? false : wasPaused);
  }

  Widget _battleGuideStep(int number, String title, String description) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 27,
            height: 27,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: signal.withValues(alpha: .14),
              border: Border.all(color: signal.withValues(alpha: .6)),
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: const TextStyle(
                color: signal,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: const TextStyle(color: mist, fontSize: 12, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      );

  Future<void> _showBossRewardDialog() async {
    final b = battle!;
    final reward = await showDialog<BossReward>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: panel,
        title: const Text('보스 격파 보상 선택'),
        children: [
          SimpleDialogOption(
            onPressed: () =>
                Navigator.of(dialogContext).pop(BossReward.coins),
            child: const Row(
              children: [
                Icon(Icons.toll_rounded, color: signal),
                SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('코인 +100'),
                    Text('타워 건설 자원 획득', style: TextStyle(color: mist, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () =>
                Navigator.of(dialogContext).pop(BossReward.towerPower),
            child: const Row(
              children: [
                Icon(Icons.bolt_rounded, color: danger),
                SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('타워 화력 +25%'),
                    Text('이번 작전 동안 계속 적용', style: TextStyle(color: mist, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: b.lives < 5
                ? () => Navigator.of(dialogContext).pop(BossReward.repair)
                : null,
            child: Row(
              children: [
                Icon(Icons.shield_rounded, color: b.lives < 5 ? signal : mist),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('목표역 내구도 +1'),
                    Text(
                      b.lives < 5 ? '목숨 회복' : '내구도가 이미 가득 참',
                      style: const TextStyle(color: mist, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() {
      if (reward != null) b.claimBossReward(reward);
      rewardDialogOpen = false;
      paused = false;
    });
  }

  void selectAt(Offset point, {required double hitRadius}) {
    final station = game?.stationAt(point, radius: hitRadius);
    if (station == null || paused || battle?.status != 'playing') return;
    setState(() => selected = station);
    showStationSheet();
  }

  Future<void> showStationSheet() async {
    if (stationDialogOpen) return;
    stationDialogOpen = true;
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
    ).whenComplete(() => stationDialogOpen = false);
  }

  Widget stationControls(BuildContext context, StateSetter modalSetState) {
    final stations = network!['stations'] as Map<String, dynamic>;
    final ids = stations.keys.toList()..sort();
    final info = stations[selected] as Map<String, dynamic>;
    final b = battle!;
    final ended = b.status != 'playing';
    final canBuild = !paused && !ended && !placements.containsKey(selected) && placements.length < 12 && b.coins >= 30;
    final installed = placements[selected];
    final buildLabel = placements.containsKey(selected)
        ? '${placements[selected]} 배치 완료'
        : placements.length >= 12 ? '배치 한도 도달 · 12 / 12'
        : b.coins < 30 ? '건설까지 ${30 - b.coins}코인 부족' : '$tower 건설 · 30코인';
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
                      IconButton(tooltip: '지도로 돌아가기', icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()),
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
                  const SizedBox(height: 8),
                  Text('전투 일시정지 중 · 보유 ${b.coins}코인', style: const TextStyle(color: mist)),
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
                  if (installed != null) ...[
                    Text('$installed · Lv.${widget.progress.levels[installed] ?? 1}'),
                    Text('내구도 ${b.towerHealth[selected]?.ceil() ?? 0} / ${Battle.towerMaxHealth.ceil()} · 사거리 ${b.towerRange(installed)}역'),
                  ] else ...[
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
                    '${towerRole(tower)} · 사거리 ${b.towerRange(tower)}역',
                    style: const TextStyle(
                      color: mist,
                      fontSize: 11,
                    ),
                  ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: installed != null ? () => Navigator.of(context).pop() : canBuild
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
                  installed != null ? '지도로 돌아가기' : buildLabel,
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
          IconButton(
            onPressed: ended ? null : () => _showBattleGuide(),
            tooltip: '게임 방법',
            icon: const Icon(Icons.help_outline_rounded),
          ),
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
                            b.bossSpawned
                                ? 'BOSS ${b.bossesSpawned}/4 · 제한시간'
                                : b.bossesSpawned >= Battle.bossSpawnTimes.length
                                    ? '최종 감염체 정리'
                                    : 'BOSS ${b.bossesSpawned + 1}/4 출현까지',
                            color: b.bossSpawned ? danger : mist,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            b.bossSpawned
                                ? '00:${b.bossTimeRemaining.ceil().toString().padLeft(2, '0')}'
                                : b.bossesSpawned >= Battle.bossSpawnTimes.length
                                    ? '진압 중'
                                    : '00:${b.nextBossIn.ceil().toString().padLeft(2, '0')}',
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
                      value: b.bossSpawned
                          ? (b.bossTimeRemaining / Battle.bossTimeLimit).clamp(0.0, 1.0)
                          : b.bossesSpawned >= Battle.bossSpawnTimes.length
                              ? 1.0
                              : (1.0 - b.nextBossIn / 25).clamp(0.0, 1.0),
                      minHeight: 2,
                      color: b.activeZombieCount >= Battle.zombieLimit * .8
                          ? danger
                          : b.bossSpawned
                              ? danger
                              : signal,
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
                                '감염체 ${b.activeZombieCount}/${Battle.zombieLimit}  ·  타워 ${placements.length}/12',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: b.activeZombieCount >= Battle.zombieLimit * .8
                                      ? danger
                                      : mist,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _zoomTo100Meters,
                              child: const Text('100m', style: TextStyle(fontSize: 11)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xe6101720),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: line),
                              ),
                              child: Text(
                                _buildLabel,
                                style: const TextStyle(
                                  fontSize: 8,
                                  color: mist,
                                  fontWeight: FontWeight.w700,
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
                          key: mapViewportKey,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: InteractiveViewer(
                                  transformationController: transform,
                                  minScale: 1,
                                  maxScale: 256,
                                  boundaryMargin: const EdgeInsets.all(80),
                                  child: Center(
                                    child: AspectRatio(
                                      aspectRatio: DaeguMapGeometry.mapWidth / DaeguMapGeometry.mapHeight,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          LayoutBuilder(
                                            builder: (context, box) =>
                                                GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTapUp: paused || ended
                                                  ? null
                                                  : (event) => selectAt(
                                                      Offset(
                                                        event.localPosition.dx *
                                                            DaeguMapGeometry.mapWidth /
                                                            box.maxWidth,
                                                        event.localPosition.dy *
                                                            DaeguMapGeometry.mapHeight /
                                                            box.maxHeight,
                                                      ),
                                                      hitRadius:
                                                          26 *
                                                          DaeguMapGeometry.mapWidth /
                                                          box.maxWidth /
                                                          transform.value.getMaxScaleOnAxis(),
                                                    ),
                                              child: GameWidget(game: game!),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(right: 4, bottom: 24, child: _mapScaleBar()),
                              Positioned(
                                left: 4, bottom: 0,
                                child: IconButton(
                                  onPressed: _showMapCredits,
                                  tooltip: '지도 출처',
                                  style: TextButton.styleFrom(
                                    backgroundColor: const Color(0xe6101720),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.info_outline_rounded, size: 16),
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
                          '역을 눌러 타워 건설 · 두 손가락으로 확대 · ? 도움말',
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
    this.geometry,
    this.backgroundImage,
    this.selected,
    this.zoomScale,
    this.visibleMapRect,
    this.battle,
    this.towerImages,
    this.zombieImages,
  );

  static const mapWidth = DaeguMapGeometry.mapWidth;
  static const mapHeight = DaeguMapGeometry.mapHeight;

  final Map<String, dynamic> network;
  final DaeguMapGeometry geometry;
  final ui.Image backgroundImage;
  final String Function() selected;
  final double Function() zoomScale;
  final Rect Function() visibleMapRect;
  final tileMap = DaeguTileMap();
  Battle battle;
  final Map<String, ui.Image> towerImages;
  final Map<String, ui.Image> zombieImages;
  late final Map<String, Map<String, Map<String, Path>>> _railPathsByTile =
      _splitRailPathsByTile();
  Map<String, String> get placements => battle.placements;
  Map<String, Offset> get points => geometry.stationPoints;

  Map<String, Map<String, Map<String, Path>>> _splitRailPathsByTile() {
    final byTile = <String, Map<String, Map<String, Path>>>{};
    final lastPointByRail = <String, Offset>{};
    const tileWorldSize =
        DaeguTileMap.tileSize / DaeguMapGeometry.sourcePixelsPerUnit;

    void addSegment(String line, String type, Offset a, Offset b) {
      final minX = (math.min(a.dx, b.dx) / tileWorldSize).floor().clamp(
        0,
        DaeguTileMap.columns - 1,
      ).toInt();
      final maxX = (math.max(a.dx, b.dx) / tileWorldSize).floor().clamp(
        0,
        DaeguTileMap.columns - 1,
      ).toInt();
      final minY = (math.min(a.dy, b.dy) / tileWorldSize).floor().clamp(
        0,
        DaeguTileMap.rows - 1,
      ).toInt();
      final maxY = (math.max(a.dy, b.dy) / tileWorldSize).floor().clamp(
        0,
        DaeguTileMap.rows - 1,
      ).toInt();
      for (var y = minY; y <= maxY; y++) {
        for (var x = minX; x <= maxX; x++) {
          final bounds = Rect.fromLTWH(
            x * tileWorldSize,
            y * tileWorldSize,
            tileWorldSize,
            tileWorldSize,
          );
          final clipped = _clipRailSegment(a, b, bounds);
          if (clipped == null) continue;
          final tile = byTile.putIfAbsent('${x}_$y', () => {});
          final linePaths = tile.putIfAbsent(line, () => {});
          final path = linePaths.putIfAbsent(type, Path.new);
          final railKey = '${x}_$y|$line|$type';
          final lastPoint = lastPointByRail[railKey];
          if (lastPoint != null && (lastPoint - clipped.$1).distance < .001) {
            path.lineTo(clipped.$2.dx, clipped.$2.dy);
          } else {
            path
              ..moveTo(clipped.$1.dx, clipped.$1.dy)
              ..lineTo(clipped.$2.dx, clipped.$2.dy);
          }
          lastPointByRail[railKey] = clipped.$2;
        }
      }
    }

    for (final lineEntry in geometry.routePaths.entries) {
      for (final typeEntry in lineEntry.value.entries) {
        for (final metric in typeEntry.value.computeMetrics()) {
          final steps = math.max(1, (metric.length / .5).ceil());
          var previous = metric.getTangentForOffset(0)?.position;
          for (var i = 1; i <= steps; i++) {
            final current = metric
                .getTangentForOffset(metric.length * i / steps)
                ?.position;
            if (previous != null && current != null) {
              addSegment(lineEntry.key, typeEntry.key, previous, current);
            }
            previous = current;
          }
        }
      }
    }
    return byTile;
  }

  (Offset, Offset)? _clipRailSegment(Offset a, Offset b, Rect rect) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    var start = 0.0;
    var end = 1.0;
    final p = [-dx, dx, -dy, dy];
    final q = [
      a.dx - rect.left,
      rect.right - a.dx,
      a.dy - rect.top,
      rect.bottom - a.dy,
    ];
    for (var i = 0; i < 4; i++) {
      if (p[i] == 0) {
        if (q[i] < 0) return null;
        continue;
      }
      final t = q[i] / p[i];
      if (p[i] < 0) {
        start = math.max(start, t);
      } else {
        end = math.min(end, t);
      }
      if (start > end) return null;
    }
    return (
      Offset(a.dx + start * dx, a.dy + start * dy),
      Offset(a.dx + end * dx, a.dy + end * dy),
    );
  }

  @override
  Color backgroundColor() => const Color(0x00000000);

  String? stationAt(Offset point, {required double radius}) =>
      geometry.nearestStation(point, radius: radius);

  void _drawRailOverlay(
    Canvas canvas,
    Path path,
    double opacity,
    double objectZoom,
    double screenScale,
  ) {
    const density = DaeguMapGeometry.sourcePixelsPerUnit;
    const ballast = Color(0xff211b16);
    const rust = Color(0xff6d523a);
    if (screenScale / density >= .16) {
      canvas.drawPath(
        path,
        Paint()
          ..color = ballast.withValues(alpha: .96 * opacity)
          ..strokeWidth = 27 / density
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
      tileMap.art.tracks(canvas, path, opacity, density);
      return;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = ballast.withValues(alpha: .94 * opacity)
        ..strokeWidth = 35 / objectZoom
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = rust.withValues(alpha: .9 * opacity)
        ..strokeWidth = 18 / objectZoom
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );

    final leftRail = Path();
    final rightRail = Path();
    final sleeperSpacing = (14 / screenScale).clamp(1.5, 48.0).toDouble();
    for (final metric in path.computeMetrics()) {
      final railOffset = 3.7 / objectZoom;
      for (final side in [-1.0, 1.0]) {
        final rail = side < 0 ? leftRail : rightRail;
        var first = true;
        for (var distance = 0.0; distance <= metric.length; distance += sleeperSpacing) {
          final tangent = metric.getTangentForOffset(distance);
          if (tangent == null) continue;
          final normal = Offset(-tangent.vector.dy, tangent.vector.dx);
          final point = tangent.position;
          final railPoint = point + normal * railOffset * side;
          if (first) {
            rail.moveTo(railPoint.dx, railPoint.dy);
            first = false;
          } else {
            rail.lineTo(railPoint.dx, railPoint.dy);
          }
          if (side < 0) {
            final sleeper = Path()
              ..moveTo(
                point.dx - normal.dx * 8 / objectZoom,
                point.dy - normal.dy * 8 / objectZoom,
              )
              ..lineTo(
                point.dx + normal.dx * 8 / objectZoom,
                point.dy + normal.dy * 8 / objectZoom,
              );
            canvas.drawPath(
              sleeper,
              Paint()
                ..color = const Color(0xff171512).withValues(alpha: .94 * opacity)
                ..strokeWidth = 2.9 / objectZoom
                ..strokeCap = StrokeCap.round,
            );
          }
        }
        final end = metric.getTangentForOffset(metric.length);
        if (end != null) {
          final normal = Offset(-end.vector.dy, end.vector.dx);
          final point = end.position + normal * railOffset * side;
          rail.lineTo(point.dx, point.dy);
        }
      }
    }
    final railPaint = Paint()
      ..color = const Color(0xffb5a184).withValues(alpha: .9 * opacity)
      ..strokeWidth = 1.65 / objectZoom
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(leftRail, railPaint);
    canvas.drawPath(rightRail, railPaint);
  }

  void _drawStationStructure(
    Canvas canvas,
    Offset center,
    Color lineColor,
    String trackType,
    double bearing,
    double objectZoom,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(bearing);
    canvas.scale(1.18 / objectZoom);
    final shadow = Paint()..color = const Color(0xaa05090b);
    final concrete = Paint()..color = const Color(0xff77766e);
    final roof = Paint()..color = const Color(0xff283238);
    final glass = Paint()..color = const Color(0xff8da39f).withValues(alpha: .82);
    final edge = Paint()
      ..color = const Color(0xffc4b89b)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    if (trackType == 'elevated') {
      // Daegu Line 3 uses elevated monorail stations: a long island platform,
      // roof canopy, glass sides, and visible access core.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-23, -7, 46, 17),
          const Radius.circular(3),
        ),
        shadow,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-21, -9, 42, 14),
          const Radius.circular(2),
        ),
        concrete,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-14, -12, 28, 12),
          const Radius.circular(2),
        ),
        roof,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-11, -10.5, 22, 1.7),
          const Radius.circular(1),
        ),
        glass,
      );
      for (final x in [-17.0, 17.0]) {
        canvas.drawLine(Offset(x, -8), Offset(x, 3), edge);
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -5, 8, 7),
          const Radius.circular(1),
        ),
        Paint()..color = lineColor,
      );
    } else if (trackType == 'surface') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-18, -7, 36, 14),
          const Radius.circular(2),
        ),
        shadow,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-16, -9, 32, 12),
          const Radius.circular(2),
        ),
        concrete,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-11, -11, 22, 8),
          const Radius.circular(2),
        ),
        roof,
      );
      canvas.drawLine(const Offset(-9, -9), const Offset(9, -9), glass);
      canvas.drawLine(const Offset(-13, 1), const Offset(13, 1), edge);
      canvas.drawRect(
        const Rect.fromLTWH(-3, 2, 6, 3),
        Paint()..color = lineColor,
      );
    } else {
      // Underground platforms stay below the map; only the real-world surface
      // entrance pavilion and stairwell are added to the existing background.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-10, -7, 20, 14),
          const Radius.circular(2),
        ),
        shadow,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-8, -9, 16, 11),
          const Radius.circular(2),
        ),
        concrete,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-6, -11, 12, 7),
          const Radius.circular(2),
        ),
        roof,
      );
      canvas.drawLine(const Offset(-4, -9), const Offset(4, -9), glass);
      for (var stair = 0; stair < 3; stair++) {
        final y = 3.0 + stair * 2.0;
        canvas.drawLine(Offset(-5, y), Offset(5, y), edge);
      }
      canvas.drawRect(
        const Rect.fromLTWH(-3, -5, 6, 3),
        Paint()..color = lineColor,
      );
    }
    canvas.restore();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    canvas.save();
    canvas.scale(size.x / mapWidth, size.y / mapHeight);
    canvas.drawImageRect(
      backgroundImage,
      Rect.fromLTWH(
        0,
        0,
        backgroundImage.width.toDouble(),
        backgroundImage.height.toDouble(),
      ),
      const Rect.fromLTWH(0, 0, mapWidth, mapHeight),
      Paint()..filterQuality = FilterQuality.high,
    );
    final zoom = zoomScale();
    final objectZoom = math.max(1.0, zoom / 2);
    tileMap.render(
      canvas,
      visible: visibleMapRect(),
      mapWidth: mapWidth,
      screenPixelsPerUnit: size.x / mapWidth * zoom,
    );
    final screenScale = size.x / mapWidth * zoom;
    final railVisible = visibleMapRect();
    const tileWorldSize =
        DaeguTileMap.tileSize / DaeguMapGeometry.sourcePixelsPerUnit;
    final tileX0 = (railVisible.left / tileWorldSize).floor().clamp(
      0,
      DaeguTileMap.columns - 1,
    ).toInt();
    final tileX1 = (railVisible.right / tileWorldSize).floor().clamp(
      0,
      DaeguTileMap.columns - 1,
    ).toInt();
    final tileY0 = (railVisible.top / tileWorldSize).floor().clamp(
      0,
      DaeguTileMap.rows - 1,
    ).toInt();
    final tileY1 = (railVisible.bottom / tileWorldSize).floor().clamp(
      0,
      DaeguTileMap.rows - 1,
    ).toInt();
    for (var y = tileY0; y <= tileY1; y++) {
      for (var x = tileX0; x <= tileX1; x++) {
        final tileRoutes = _railPathsByTile['${x}_$y'];
        if (tileRoutes == null) continue;
        final railsByType = <String, Path>{};
        for (final lineEntry in tileRoutes.values) {
          for (final typeEntry in lineEntry.entries) {
            railsByType
                .putIfAbsent(typeEntry.key, Path.new)
                .addPath(typeEntry.value, Offset.zero);
          }
        }
        for (final entry in railsByType.entries) {
          _drawRailOverlay(
            canvas,
            entry.value,
            entry.key == 'underground' ? .42 : 1,
            objectZoom,
            screenScale,
          );
        }
      }
    }
    if (zoom >= 3.5) {
      for (final entry in geometry.stationPoints.entries) {
        final station = network['stations'][entry.key] as Map<String, dynamic>;
        _drawStationStructure(
          canvas,
          entry.value,
          const Color(0xff9b7956),
          geometry.stationTrackTypes[entry.key] ?? 'underground',
          geometry.stationBearings[entry.key] ?? 0,
          objectZoom,
        );
      }
    }
    canvas.scale(1 / objectZoom);
    final positions = points.map((name, point) => MapEntry(name, point * objectZoom));
    Offset zombiePoint(Zombie zombie) {
      if (zombie.attackingTower != null) {
        final attackers = battle.zombies
            .where((other) => other.attackingTower == zombie.attackingTower)
            .toList();
        final attackIndex = attackers.indexOf(zombie);
        final lane = attackIndex % 3 - 1;
        final row = attackIndex ~/ 3;
        return positions[zombie.attackingTower]! +
            Offset((-32 - row * 10).toDouble(), lane * 13.0);
      }
      if (zombie.edge >= zombie.path.length - 1) {
        return positions[zombie.path.last]!;
      }
      final from = zombie.path[zombie.edge];
      final to = zombie.path[zombie.edge + 1];
      final length = battle.distance(from, to);
      final progress = length <= 0
          ? 0.0
          : (zombie.progress / length).clamp(0.0, 1.0).toDouble();
      return geometry.pointAlongConnection(from, to, progress) * objectZoom;
    }

    String zombieFacing(Zombie zombie) {
      if (zombie.path.length < 2) return 'down';
      var edge = zombie.edge;
      if (zombie.attackingTower != null && edge > 0) edge--;
      if (edge >= zombie.path.length - 1) edge = zombie.path.length - 2;
      final from = zombie.path[edge];
      final to = zombie.path[edge + 1];
      final length = battle.distance(from, to);
      final progress = zombie.attackingTower != null || length <= 0
          ? .9
          : (zombie.progress / length).clamp(0.0, .95).toDouble();
      final start = geometry.pointAlongConnection(from, to, progress);
      final end = geometry.pointAlongConnection(
        from,
        to,
        (progress + .08).clamp(0.0, 1.0).toDouble(),
      );
      var delta = end - start;
      if (delta.distanceSquared < .001) {
        delta = geometry.pointAlongConnection(from, to, 1) -
            geometry.pointAlongConnection(from, to, 0);
      }
      if (delta.dx.abs() >= delta.dy.abs()) {
        return delta.dx >= 0 ? 'right' : 'left';
      }
      return delta.dy >= 0 ? 'down' : 'up';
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
    final zombieOverlayRects = <Rect>[];
    for (final zombie in battle.zombies) {
      if (battle.isHidden(zombie)) continue;
      final p = zombiePoint(zombie);
      final body = zombie.boss ? danger : const Color(0xffd9edaa);
      final scale = (zombie.boss ? 2.6 : 2.0) * .7;
      final phase = battle.elapsed * (zombie.crawler ? 15 : 10) +
          zombie.path.length * 1.7;
      final stride = math.sin(phase) * 2;
      final bob = math.sin(phase * 2).abs() * (zombie.boss ? 1.2 : 2.4);
      final lean = math.sin(phase) * (zombie.crawler ? .07 : .035);
      final facing = zombieFacing(zombie);
      final walkDirection = facing == 'right' ? 'left' : facing;
      final walkSprite = !zombie.boss && !zombie.crawler
          ? zombieImages['commuter_walk_$walkDirection']
          : null;
      final sprite =
          walkSprite ??
          zombieImages[
            zombie.boss ? 'boss' : zombie.crawler ? 'crawler' : 'commuter'
          ];
      final walkFrame =
          ((battle.elapsed * 12).floor() + zombie.path.length * 2) % 24;
      final spriteSource = walkSprite == null
          ? Rect.fromLTWH(
              0,
              0,
              sprite?.width.toDouble() ?? 0,
              sprite?.height.toDouble() ?? 0,
            )
          : Rect.fromLTWH(
              (walkFrame % 6) * (walkSprite.width / 6),
              (walkFrame ~/ 6) * (walkSprite.height / 4),
              walkSprite.width / 6,
              walkSprite.height / 4,
            );
      canvas.drawOval(
        Rect.fromCenter(
          center: p + Offset(0, 3),
          width: 16 + math.sin(phase).abs() * 4,
          height: 5,
        ),
        Paint()..color = mist.withValues(alpha: .13),
      );
      canvas.save();
      final spriteX = p.dx + stride * .5;
      canvas.translate(spriteX, p.dy - bob);
      canvas.rotate(lean + math.sin(phase) * .025);
      canvas.scale(facing == 'right' ? -scale : scale, scale);
      canvas.drawOval(
        const Rect.fromLTWH(-13, -1, 26, 8),
        Paint()..color = const Color(0x99000000),
      );
      if (sprite != null) {
        canvas.drawImageRect(
          sprite,
          spriteSource,
          Rect.fromLTWH(-23, -62, 46, 62),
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
      canvas.restore();

      final healthWidth = (zombie.boss ? 34.0 : 24.0) * scale;
      final healthHeight = 4.0 * scale;
      final healthRect = Rect.fromCenter(
        center: Offset(
          spriteX,
          p.dy - bob - 54 * scale - 7 * scale,
        ),
        width: healthWidth,
        height: healthHeight,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(healthRect, const Radius.circular(3)),
        Paint()..color = const Color(0xdd101820),
      );
      final healthFill = Rect.fromLTWH(
        healthRect.left,
        healthRect.top,
        healthRect.width * (zombie.hp / zombie.maxHp).clamp(0.0, 1.0),
        healthRect.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(healthFill, const Radius.circular(3)),
        Paint()..color = body,
      );
      zombieOverlayRects.add(
        Rect.fromLTRB(
          healthRect.left - 5,
          healthRect.top - 4,
          healthRect.right + 5,
          p.dy + 6,
        ),
      );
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
    final stationObstacleRects = <String, Rect>{};
    for (final entry in positions.entries) {
      final station = network['stations'][entry.key] as Map<String, dynamic>;
      final lines = station['lines'] as List;
      final radius = lines.length > 1 ? 7.0 : station['degree'] == 1 ? 6.0 : 4.5;
      var obstacle = Rect.fromCircle(center: entry.value, radius: radius + 7);
      if (placements.containsKey(entry.key)) {
        obstacle = obstacle.expandToInclude(
          Rect.fromLTWH(
            entry.value.dx - 34,
            entry.value.dy - 70,
            68,
            78,
          ),
        );
      }
      stationObstacleRects[entry.key] = obstacle;
    }
    final usedLabelRects = <Rect>[...zombieOverlayRects];
    final stationEntries = positions.entries.toList()
      ..sort((a, b) {
        int priority(String name) {
          final station = network['stations'][name] as Map<String, dynamic>;
          if (name == selected()) return 0;
          if (placements.containsKey(name)) return 1;
          if ((station['lines'] as List).length > 1) return 2;
          if (station['degree'] == 1) return 3;
          return 4;
        }
        return priority(a.key).compareTo(priority(b.key));
      });
    Rect fitLabelRect(Rect rect) {
      final dx = rect.left < 0
          ? -rect.left
          : rect.right > mapWidth * objectZoom
              ? mapWidth * objectZoom - rect.right
              : 0.0;
      final dy = rect.top < 0
          ? -rect.top
          : rect.bottom > mapHeight * objectZoom
              ? mapHeight * objectZoom - rect.bottom
              : 0.0;
      return rect.shift(Offset(dx, dy));
    }

    for (final entry in stationEntries) {
      final station = network['stations'][entry.key] as Map<String, dynamic>;
      final placed = placements[entry.key];
      final isSelected = entry.key == selected();
      final important = isSelected || entry.key == '반월당';
      final p = entry.value;
      final stationLines = (station['lines'] as List).cast<String>();
      const stationColor = Color(0xffb5a184);
      final markerRadius = stationLines.length > 1
          ? 7.0
          : station['degree'] == 1
          ? 6.0
          : 4.5;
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
      if (isSelected) {
        canvas.drawCircle(
          p,
          markerRadius + 8,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      canvas.drawCircle(
        p,
        markerRadius,
        Paint()..color = stationColor,
      );
      canvas.drawCircle(
        p,
        markerRadius,
        Paint()
          ..color = Colors.white.withValues(alpha: .95)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stationLines.length > 1 ? 2 : 1.5,
      );
      if (placed != null) {
        // A compact contact shadow sits directly under the tower base.
        canvas.drawOval(
          Rect.fromCenter(
            center: p + const Offset(0, 1),
            width: 52,
            height: 8,
          ),
          Paint()
            ..color = const Color(0x66000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: p,
            width: 38,
            height: 5,
          ),
          Paint()..color = const Color(0x99000000),
        );
        final towerImage = towerImages[placed];
        if (towerImage != null) {
          final imageSize = Rect.fromLTWH(
            0,
            0,
            towerImage.width.toDouble(),
            towerImage.height.toDouble(),
          );
          final destination = Rect.fromLTWH(p.dx - 26, p.dy - 58, 52, 62);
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
        final health = (battle.towerHealth[entry.key] ?? 0)
            .clamp(0.0, Battle.towerMaxHealth)
            .toDouble();
        final healthRatio = health / Battle.towerMaxHealth;
        final healthRect = Rect.fromLTWH(p.dx - 19, p.dy + 6, 38, 5);
        final healthColor = healthRatio > .6
            ? signal
            : healthRatio > .3
            ? const Color(0xffffc857)
            : danger;
        canvas.drawRRect(
          RRect.fromRectAndRadius(healthRect, const Radius.circular(3)),
          Paint()..color = const Color(0xe6101720),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              healthRect.left,
              healthRect.top,
              healthRect.width * healthRatio,
              healthRect.height,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = healthColor,
        );
      }

      final showName = geometry.shouldShowStationName(entry.key);
      if (showName) {
        final labelText = placed != null
            ? '${entry.key} · Lv.${battle.towerLevels[placed] ?? 1}'
            : entry.key;
        final renderScale = size.x / mapWidth * zoom / objectZoom;
        final labelPixels = (10 + (zoomScale() - 1) * 1.4)
            .clamp(10.0, 17.0)
            .toDouble();
        final padding = 2 / renderScale;
        final painter = TextPainter(
          text: TextSpan(
            text: labelText,
            style: TextStyle(
              color: Colors.white,
              fontSize: labelPixels * .5 / renderScale,
              fontWeight: FontWeight.w700,
              shadows: [
                Shadow(color: Colors.black, blurRadius: 1 / renderScale),
              ],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final gap = 4 / renderScale;
        final offsets = <Offset>[
          if (placed != null)
            Offset(-painter.width / 2, -58 - painter.height - gap),
          if (isSelected || placed != null)
            Offset(markerRadius + gap, -painter.height / 2),
          Offset(-painter.width - markerRadius - gap, -painter.height / 2),
          Offset(-painter.width / 2, -painter.height - markerRadius - gap),
          Offset(-painter.width / 2, markerRadius + gap),
        ];
        Offset? labelAt;
        Rect? labelRect;
        for (final offset in offsets) {
          final raw = Rect.fromLTWH(
            p.dx + offset.dx - padding,
            p.dy + offset.dy - padding,
            painter.width + padding * 2,
            painter.height + padding * 2,
          );
          final candidate = fitLabelRect(raw);
          final overlapsStation = stationObstacleRects.entries.any(
            (other) =>
                (other.key != entry.key || placed != null) &&
                other.value.overlaps(candidate),
          );
          if (usedLabelRects.every((used) => !used.overlaps(candidate)) &&
              !overlapsStation) {
            labelRect = candidate;
            labelAt = Offset(candidate.left + padding, candidate.top + padding);
            break;
          }
        }
        if (labelAt == null) {
          labelRect = fitLabelRect(
            Rect.fromLTWH(
              p.dx + offsets.first.dx - padding,
              p.dy + offsets.first.dy - padding,
              painter.width + padding * 2,
              painter.height + padding * 2,
            ),
          );
          labelAt = Offset(labelRect.left + padding, labelRect.top + padding);
        }
        if (labelAt != null && labelRect != null) {
          usedLabelRects.add(labelRect);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              labelRect,
              const Radius.circular(2),
            ),
            Paint()..color = const Color(0xe60b1116),
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              labelRect,
              const Radius.circular(2),
            ),
            Paint()
              ..color = stationColor.withValues(alpha: .9)
              ..style = PaintingStyle.stroke
              ..strokeWidth = .75 / renderScale,
          );
          painter.paint(canvas, labelAt);
        }
      }
    }
    canvas.restore();
  }
}
