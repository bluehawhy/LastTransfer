import 'dart:convert';
import 'dart:async';

import 'audio/game_sound.dart';
import 'progression.dart';
import 'stage_network.dart';
import 'scene3d/host.dart';
import 'scene3d/model.dart';
import 'daegu_map_geometry.dart';
import 'daegu_tile_map.dart';
import 'surface/region_surface.dart';
import 'ui/game_style.dart';
import 'ui/battle_view_state.dart';
import 'ui/field_zoom.dart';
import 'ui/global_banner.dart';
import 'ui/ruins_art.dart';

import 'battle.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart' hide Matrix4;
import 'package:flutter/gestures.dart' show PointerScrollEvent, PointerScaleEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

part 'ui/campaign.dart';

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

      final pixelsData = await source.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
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

      ui.decodeImageFromPixels(pixels, width, height, ui.PixelFormat.rgba8888, (
        transparentImage,
      ) {
        source.dispose();
        if (!mounted) {
          transparentImage.dispose();
          return;
        }
        setState(() => _image = transparentImage);
      });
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
        const _RuinsBackdrop(),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                const RuinsBanner(RuinsArt.arsenal, height: 132),
                const SizedBox(height: 16),
                const Eyebrow('보유 타워'),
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
                                      color: coal,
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                      widget.progress.coins < cost ||
                                          level == 10
                                      ? null
                                      : () => setState(() {
                                          final changed = level == null
                                              ? widget.progress.unlock(name)
                                              : widget.progress.upgrade(name);
                                          if (changed) playMenuSound(level == null ? 'unlock' : 'upgrade');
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
  SoundPreferences _sound = SoundPreferences.load();

  void _changeSound({bool? enabled, double? music, double? effects}) {
    setState(() => _sound = _sound.update(
      enabled: enabled, music: music, effects: effects,
    ));
  }

  Widget _volume(String title, double value, ValueChanged<double> change, {bool preview = false}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$title · ${(value * 100).round()}%'),
        Slider(
          value: value, divisions: 20, label: '${(value * 100).round()}%',
          onChanged: _sound.enabled ? change : null,
          onChangeEnd: _sound.enabled && preview ? (_) => playMenuSound('reward') : null,
      semanticFormatterCallback: (value) => '$title ${(value * 100).round()}퍼센트',
        ),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('설정')),
    body: Stack(
      fit: StackFit.expand,
      children: [
        const _RuinsBackdrop(),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                const RuinsBanner(RuinsArt.radio, height: 120),
                const SizedBox(height: 16),
                const Eyebrow('게임 설정'),
                const SizedBox(height: 18),
                GamePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('사운드'),
                        subtitle: Text(audioAvailable
                            ? '배경음과 효과음을 재생합니다.'
                            : '이 버전의 사운드는 웹에서 지원합니다.'),
                        value: audioAvailable && _sound.enabled,
                        onChanged: audioAvailable ? (enabled) => _changeSound(enabled: enabled) : null,
                      ),
                      if (audioAvailable) ...[
                        _volume('배경음', _sound.music, (value) => _changeSound(music: value)),
                        _volume('효과음', _sound.effects, (value) => _changeSound(effects: value), preview: true),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GamePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '개발 버전',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      SizedBox(height: 10),
                      Text(
                        '진행 상황은 앱 종료 시 초기화됩니다.\n전국 8개 권역을 스테이지 순서로 진행합니다.\n$_buildLabel',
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
  const MapScreen({
    super.key,
    required this.progress,
    this.stage,
  });
  final Progression progress;
  final int? stage;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with WidgetsBindingObserver {
  late final int operationStage = widget.stage ?? widget.progress.stage;
  final _pause = BattlePause();
  BattleViewport? _laidOutMap;
  late final _mapMode = BattleMapMode(
    supports3d: supportsCityView,
    saved3d: readCityPreference(),
  );
  bool _stationDialogOpen = false;
  OperationSound? _sound;

  bool get paused => _pause.manual;
  set paused(bool value) {
    _pause.manual = value;
    _syncSound();
  }
  bool get stationDialogOpen => _stationDialogOpen;
  set stationDialogOpen(bool value) {
    _stationDialogOpen = value;
    _syncSound();
  }
  bool get _suspended => _pause.suspended || stationDialogOpen || rewardDialogOpen;
  void _syncSound() => _sound?.sync(paused: _suspended);

  Future<T> _withDialogPause<T>(Future<T> Function() open) async {
    _pause.openDialog();
    _syncSound();
    try {
      return await open();
    } finally {
      _pause.closeDialog();
      _syncSound();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) {
      setState(_pause.background);
      _syncSound();
    }
  }

  List<String> get towers => widget.progress.levels.keys.toList();
  Map<String, dynamic>? network;
  Map<String, ui.Image> towerImages = {};
  Map<String, ui.Image> zombieImages = {};
  ui.Image? backgroundImage;
  Object? error;
  late String selected;
  String tower = towerNames.first;
  Timer? ticker;
  final watch = Stopwatch();
  int lastTick = 0;
  OperationReport? report;
  bool rewardDialogOpen = false;
  Battle? battle;
  DaeguMapGeometry? mapGeometry;
  Map<String, String> get placements => battle!.placements;
  final transform = TransformationController();
  final mapViewportKey = GlobalKey();
  SceneModel? _city;
  bool _field = false;
  bool _landmarkView = false;
  bool get _banwoldangField =>
      _field && selected == '반월당' && stageMapKey(operationStage) == 'daegu';
  bool get _hwajeongField =>
      _field && selected == '화정' && stageMapKey(operationStage) == 'gwangju';
  bool get _pilotField => _banwoldangField || _hwajeongField;
  double _orbit = 0, _lift = 0, _lens = 1, _pinch = 1;

  double _lastGestureScale = 1;
  int _lastFieldSwitch = -1000;

  void _toggleField({String? station}) {
    if (!_cityReady) return;
    setState(() {
      if (station != null) selected = station;
      _lastFieldSwitch = watch.elapsedMilliseconds;
      _tracking = null;
      _field = !_field;
      _landmarkView = false;
      _orbit = _lift = 0;
      _lens = 1;
    });
  }

  String? _nearbyFight(Battle b) {
    final targets = b.zombies.where((z) =>
        z.hp > 0 && z.attackingTower != null && !b.isHidden(z));
    return (targets.where((z) => z.boss).firstOrNull ??
        targets.firstOrNull)?.attackingTower;
  }

  void _zoomToField(double oldScale, Offset focus) {
    if (!_cityReady || _field || _suspended || report != null ||
        battle?.status != 'playing' || watch.elapsedMilliseconds - _lastFieldSwitch < 240) {
      return;
    }
    final layout = _mapLayout();
    if (layout == null) return;
    final scale = transform.value.getMaxScaleOnAxis();
    final ratio = layout.image.width / mapGeometry!.widthMeters;
    final center = layout.mapAt(transform.value, layout.center);
    final station = zoomStation(
      previous: oldScale * ratio,
      current: scale * ratio,
      maxPixelsPerMeter: _maxMapScale * ratio,
      width: layout.viewport.width,
      height: layout.viewport.height,
      focusX: focus.dx,
      focusY: focus.dy,
      selected: selected,
      stations: mapGeometry!.stationPoints.entries.map((entry) {
        final p = (entry.value - center) * (layout.fit * scale) + layout.center;
        return (id: entry.key, x: p.dx, y: p.dy);
      }),
    );
    if (station != null) _toggleField(station: station);
  }

  void _fieldScroll(double factor) {
    if (_suspended || !_field || factor == 1 ||
        watch.elapsedMilliseconds - _lastFieldSwitch < 175) return;
    if (factor < 1 && _lens <= .75001) {
      _toggleField();
      // Center the station just inspected: an off-center wheel entry
      // must not leave it beyond the cursor on the next approach.
      final layout = _mapLayout();
      if (layout == null) return;
      final ratio = layout.image.width / mapGeometry!.widthMeters;
      final ppm = transform.value.getMaxScaleOnAxis() * ratio;
      final back = fieldThreshold(_maxMapScale * ratio) * .72;
      if (ppm > back) _focusStation(metersPerPixel: 1 / back);
    } else {
      _changeZoom(factor);
    }
  }

  Widget _fieldControls() => Positioned.fill(
    child: Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          _fieldScroll(math.exp(-event.scrollDelta.dy / 285));
        } else if (event is PointerScaleEvent) {
          _fieldScroll(event.scale);
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _suspended ? null : showStationSheet,
        onScaleStart: (_) => _pinch = _lens,
        onScaleUpdate: (event) {
          if (_suspended) return;
          if (event.pointerCount >= 2 && _pinch * event.scale < .62) {
            _fieldScroll(event.scale);
            return;
          }
          setState(() {
            _orbit -= event.focalPointDelta.dx * .009;
            _lift = (_lift + event.focalPointDelta.dy * .009).clamp(-.7, 3).toDouble();
            _lens = (_pinch * event.scale).clamp(.75, 1.65).toDouble();
          });
        },
      ),
    ),
  );

  void _watchFight(String station) {
    setState(() {
      selected = station;
      _landmarkView = false;
      _orbit = _lift = 0;
      _lens = 1;
    });
    _focusStation();
  }
  Zombie? _tracking;
  bool get _cityReady => _mapMode.display == BattleMapDisplay.city3d;

  SceneModel _cityModel() =>
      SceneModel(stageMapKey(operationStage), mapGeometry!, battle!);

  void _toggleCity() {
    setState(() {
      _tracking = null;
      final use3d = _mapMode.toggle();
      _field = false;
      game!.showingCity = false;
      _city = use3d ? _cityModel() : null;
      saveCityPreference(use3d);
    });
    // Both renderers share the same station coordinates and camera. Changing
    // view, even during a slow load, must not discard a user's pan or zoom.
  }

  void _cityStatus(SceneModel model, {required bool ready}) {
    if (!mounted || !identical(_city, model)) return;
    setState(() {
      if (ready) {
        _mapMode.ready();
      } else {
        _mapMode.fail();
        _field = false;
        _tracking = null;
        _city = null;
      }
      game!.showingCity = _cityReady;
    });
  }

  Widget _cityLayer(SceneModel model) => Positioned.fill(
    child: CityView(
      key: ObjectKey(model),
      model: model,
      transform: transform,
      selected: selected,
      fieldCamera: _field
          ? [_orbit, _lift, _lens, if (_pilotField && _landmarkView) 1]
          : null,
      paused: _suspended,
      onReady: () => _cityStatus(model, ready: true),
      onFailure: () => _cityStatus(model, ready: false),
    ),
  );

  Widget _mapViewStatus() {
    final (label, details) = switch (_mapMode.display) {
      BattleMapDisplay.flat => ('평면 지도', '3D 보기로 바꿀 수 있습니다.'),
      BattleMapDisplay.loading3d => ('3D 로딩', '준비되는 동안 평면 지도를 표시합니다.'),
      BattleMapDisplay.city3d => _field
          ? ('현장 시점', '드래그로 회전 · 스크롤로 확대하거나 축소해 전술 지도로 복귀 · 눌러서 역 관리')
          : ('3D 지도', '역 위에서 스크롤이나 두 손가락으로 계속 확대하면 현장 시점으로 전환돼요.'),
      BattleMapDisplay.unavailable3d => (
        '3D 불가 · 평면',
        '3D를 표시하지 못해 평면으로 전환했습니다. 지도에서 다시 시도할 수 있습니다.',
      ),
    };
    return Tooltip(
      message: details,
      child: Semantics(
        label: '현재 지도: $label',
        liveRegion: true,
        child: ExcludeSemantics(
          child: Text(
            label,
            style: TextStyle(
              color: _mapMode.display == BattleMapDisplay.unavailable3d
                  ? danger : mist,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  void _trackUnit() {
    final b = battle!;
    final visible = b.zombies.where((z) => z.hp > 0 && !b.isHidden(z));
    setState(() {
      _tracking = _tracking != null ? null :
          visible.where((z) => z.boss).firstOrNull ?? visible.firstOrNull;
    });
    _follow();
  }

  void _follow() {
    final z = _tracking;
    if (_city == null || z == null) return;
    if (!battle!.zombies.contains(z) || battle!.isHidden(z) || z.hp <= 0) {
      _tracking = null;
      return;
    }
    _focusStation(focus: _city!.pose(z).position);
  }

  Widget _viewTools(Battle b) => Positioned(
    top: 8,
    left: 8,
    child: Row(children: [
      _viewButton('역 찾기', Icons.search, _suspended ? null : _findStation),
      if (supportsCityView) const SizedBox(width: 6),
      if (supportsCityView) _viewButton(
        switch (_mapMode.display) {
          BattleMapDisplay.flat => '3D 보기',
          BattleMapDisplay.unavailable3d => '3D 재시도',
          _ => '평면 보기',
        },
        _city == null ? Icons.view_in_ar : Icons.map_outlined,
        _toggleCity,
      ),
      if (_cityReady && !_field) ...[
        const SizedBox(width: 6),
        _viewButton(
          _tracking == null ? '추적' : '추적 해제',
          Icons.gps_fixed,
          _tracking != null || b.zombies.any((z) => z.hp > 0 && !b.isHidden(z))
              ? _trackUnit : null,
        ),
      ],
      if (_city != null && !_cityReady)
        const Padding(
          padding: EdgeInsets.all(8),
          child: SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
    ]),
  );

  Widget _viewButton(String label, IconData icon, VoidCallback? action) =>
      TextButton.icon(
        onPressed: action,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white54,
          backgroundColor: const Color(0xe6101720),
          textStyle: const TextStyle(fontFamily: 'Rail UI', fontSize: 12, fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(46, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        icon: Icon(icon, size: 16),
        label: Text(label),
      );
  Widget _mapZoomButton(IconData icon, String label, double factor) => IconButton(
    onPressed: () => _changeZoom(factor),
    tooltip: label,
    style: IconButton.styleFrom(
      backgroundColor: const Color(0xe6101720),
      foregroundColor: Colors.white,
    ),
    icon: Icon(icon, size: 18),
  );

  DaeguGame? game;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_mapKeys);
    loadMap();
  }

  void _finishIfNeeded() {
    final b = battle!;
    if (report != null || b.status == 'playing') return;
    report = OperationReport(
      operationStage,
      b.status == 'won',
      b.message,
      b.earnedCoins,
      b.bossesDefeated,
      math.max(0, b.lives),
    );
    widget.progress.finish(report!);
    _sound?.finish(report!.won);
    ticker?.cancel();
    watch.stop();
  }

  Future<ui.Image?> _loadBattleImage(String path) async {
    try {
      final bytes = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } catch (_) {
      return null; // The painter has a vector fallback for optional art.
    }
  }

  Future<void> _loadBattleArt(DaeguGame owner) async {
    // Give the network, guide and input priority. Set a small cap on concurrent
    // decodes so several multi-megabyte sprite sheets never block the first frame.
    final paths = [
      for (final name in towerNames) (name, towerAssetPath(name), true),
      for (final kind in ['commuter', 'crawler', 'boss'])
        (kind, zombieAssetPath(kind), false),
      for (final dir in ['up', 'down', 'left'])
        ('commuter_walk_$dir', 'assets/zombies/commuter_walk_$dir.png', false),
    ];
    for (var i = 0; i < paths.length; i += 3) {
      if (!mounted || !identical(game, owner)) return;
      await Future.wait(paths.skip(i).take(3).map((entry) async {
        final (name, path, isTower) = entry;
        final img = await _loadBattleImage(path);
        if (img == null) return;
        if (!mounted || !identical(game, owner)) {
          img.dispose();
          return;
        }
        (isTower ? towerImages : zombieImages)[name] = img;
      }));
    }
  }

  Future<void> _loadBattleGround(DaeguGame owner, String region) async {
    await Future.wait([
      _loadBattleImage(region == 'daegu'
          ? '${DaeguTileMap.assetRoot}/overview.webp'
          : '${DaeguTileMap.assetRoot}/daegu-terrain-texture-concept.png').then((img) {
        if (img == null) return;
        if (!mounted || !identical(game, owner)) {
          img.dispose();
          return;
        }
        backgroundImage = img;
        owner.backgroundImage = img;
      }),
      RegionSurface.load(region, owner.geometry.metersPerUnit).then((surface) {
        if (surface == null) return;
        if (!mounted || !identical(game, owner)) {
          surface.dispose();
          return;
        }
        setState(() => owner.regionSurface = surface);
      }),
    ]);
  }

  Future<void> loadMap() async {
    try {
      final data = await loadStageNetwork(operationStage);
      final region = stageMapKey(operationStage);
      final railRaw = region == 'daegu'
          ? await rootBundle.loadString('${DaeguTileMap.assetRoot}/rail-geometry.json')
          : null;
      if (!mounted) return;
      final geometry = DaeguMapGeometry.fromNetwork(
        data,
        railGeometry: railRaw == null
            ? null
            : jsonDecode(railRaw) as Map<String, dynamic>,
      );
      final currentBattle = Battle(
        data,
        towerLevels: widget.progress.levels,
        onCoinsChanged: (value) => widget.progress.coins = value,
      )..coins = widget.progress.coins;
      if (!widget.progress.startAttempt()) {
        Navigator.pop(context);
        return;
      }
      final owner = DaeguGame(
        data, geometry, null, () => selected,
        () => transform.value.getMaxScaleOnAxis(),
        _visibleMapRect, currentBattle, towerImages, zombieImages,
      );
      setState(() {
        selected = data['target_candidate'] as String;
        network = data;
        mapGeometry = geometry;
        battle = currentBattle;
        game = owner;
        if (_mapMode.wants3d) _city = _cityModel();
      });
      watch.start();
      if (!widget.progress.hasSeenBattleGuide) {
        paused = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_showBattleGuide(firstRun: true));
        });
      } else if (_mapMode.wants3d) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !identical(game, owner) ||
              !_mapMode.wants3d || transform.value.getMaxScaleOnAxis() > 1.01) {
            return;
          }
          _focusStation(metersPerPixel: 1.25);
        });
      }
      _sound = OperationSound(stageMapKey(operationStage));
      _syncSound();
      ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!mounted || battle == null) return;
        final now = watch.elapsedMilliseconds;
        final dt = (now - lastTick) / 1000;
        lastTick = now;
        var openReward = false;
        setState(() {
          if (!_suspended) {
            final b = battle!;
            final before = audioAvailable ? AudioBattleFrame.of(b) : null;
            b.update(dt);
            if (before != null) _sound?.observe(before, b);
          }
          if (battle!.status == 'playing' &&
              battle!.pendingBossRewards > 0 &&
              !_suspended) {
            rewardDialogOpen = true;
            _syncSound();
            openReward = true;
          }
          _finishIfNeeded();
        });
        if (!_suspended) _follow();
        if (openReward) _showBossRewardDialog();
      });
      unawaited(_loadBattleGround(owner, region));
      unawaited(_loadBattleArt(owner));
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_mapKeys);
    _sound?.dispose();
    _sound = null;
    ticker?.cancel();
    watch.stop();
    game?.disposeMap();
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

  static const _mapSize = Size(DaeguMapGeometry.mapWidth, DaeguMapGeometry.mapHeight);
  double get _maxMapScale => math.max(256.0, mapGeometry!.widthMeters / 160);

  BattleViewport? _mapLayout() {
    final box = mapViewportKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) return null;
    return BattleViewport(box.size, _mapSize);
  }

  void _checkMapLayout(Size size) {
    if (size.isEmpty) return;
    final previous = _laidOutMap;
    if (previous?.viewport == size) return;
    final next = BattleViewport(size, _mapSize);
    _laidOutMap = next;
    if (previous == null) return;
    if (transform.value.getMaxScaleOnAxis() <= 1.00001) return;
    final current = transform.value.clone();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_laidOutMap, next)) return;
      transform.value = next.preserve(previous, current, _maxMapScale);
    });
  }

  void _resetCamera() {
    if (_field) setState(() => _field = false);
    _tracking = null;
    transform.value = Matrix4.identity();
  }

  void _changeZoom(double factor) {
    if (_field) {
      setState(() => _lens = (_lens * factor).clamp(.75, 1.65).toDouble());
      return;
    }
    final layout = _mapLayout();
    if (layout == null) return;
    final oldScale = transform.value.getMaxScaleOnAxis();
    final zoom = (oldScale * factor).clamp(1.0, _maxMapScale).toDouble();
    _tracking = null;
    transform.value = zoom == 1 ? Matrix4.identity() :
        layout.centered(layout.mapAt(transform.value, layout.center), zoom);
    if (factor > 1) _zoomToField(oldScale, layout.center);
  }

  bool _mapKeys(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (!mounted || game == null || report != null ||
        event is! KeyDownEvent || ModalRoute.of(context)?.isCurrent != true ||
        keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) {
      return false;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.keyP) {
      setState(() => paused = !paused);
    } else if (paused) {
      return false;
    } else if (key == LogicalKeyboardKey.keyF) {
      unawaited(_findStation());
    } else if (key == LogicalKeyboardKey.keyM && supportsCityView) {
      _toggleCity();
    } else if (key == LogicalKeyboardKey.keyC && _cityReady) {
      _toggleField();
    } else if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      _resetCamera();
    } else if (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.numpadAdd || event.character == '+') {
      _changeZoom(1.35);
    } else if (key == LogicalKeyboardKey.minus || key == LogicalKeyboardKey.numpadSubtract) {
      _changeZoom(1 / 1.35);
    } else {
      return false;
    }
    return true;
  }

  Rect _visibleMapRect() {
    final layout = _mapLayout();
    if (layout == null || layout.image.width == 0) {
      return const Rect.fromLTWH(
        0,
        0,
        DaeguMapGeometry.mapWidth,
        DaeguMapGeometry.mapHeight,
      );
    }
    final inset = Offset(
      (layout.viewport.width - layout.image.width) / 2,
      (layout.viewport.height - layout.image.height) / 2,
    );
    final factor = DaeguMapGeometry.mapWidth / layout.image.width;
    final a = (transform.toScene(Offset.zero) - inset) * factor;
    final b =
        (transform.toScene(
              Offset(layout.viewport.width, layout.viewport.height),
            ) -
            inset) *
        factor;
    return Rect.fromPoints(a, b).intersect(
      const Rect.fromLTWH(
        0,
        0,
        DaeguMapGeometry.mapWidth,
        DaeguMapGeometry.mapHeight,
      ),
    );
  }

  void _focusStation({
    bool keepZoom = false,
    Offset? focus,
    double metersPerPixel = 1,
  }) {
    if (focus == null) _tracking = null;
    final layout = _mapLayout();
    final point = focus ?? mapGeometry?.stationPoints[selected];
    if (layout == null || point == null) return;
    if (layout.image.width <= 0) return;
    final scale = keepZoom
        ? transform.value.getMaxScaleOnAxis()
        : math.max(1.0, mapGeometry!.widthMeters / layout.image.width / metersPerPixel);
    if (keepZoom && scale <= 1) return;
    transform.value = layout.centered(point, scale.clamp(1.0, _maxMapScale).toDouble());
  }

  Widget _mapScaleBar() => AnimatedBuilder(
    animation: transform,
    builder: (context, _) {
      final layout = _mapLayout();
      if (layout == null || layout.image.width == 0)
        return const SizedBox.shrink();
      final metersPerScreenPixel =
          mapGeometry!.widthMeters /
          layout.image.width /
          transform.value.getMaxScaleOnAxis();
      final target = metersPerScreenPixel * 100;
      final magnitude = math
          .pow(10, (math.log(target) / math.ln10).floor())
          .toDouble();
      var meters = magnitude;
      for (final factor in [1, 2, 5, 10]) {
        if (factor * magnitude <= target * 1.000001)
          meters = factor * magnitude;
      }
      final label = meters >= 1000
          ? '${(meters / 1000).toStringAsFixed(0)} km'
          : '${meters.toStringAsFixed(0)} m';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        color: const Color(0xe6101720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: Colors.white),
            ),
            Container(
              width: meters / metersPerScreenPixel,
              height: 5,
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.white),
                  left: BorderSide(color: Colors.white),
                  right: BorderSide(color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Future<void> _showMapCredits() => _withDialogPause(() => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('지도 출처'),
        content: SelectableText(
          game?.regionSurface != null
              ? '${network!['city']} · OpenStreetMap 도로·건물·지표 수계 (2026-12-11)\n'
                    '광역 화면: 주요 도로와 수계 · 역 주변 확대: 도로와 건물 상세\n'
                    '복개·지하 구간은 지표에서 제외했습니다. 건물 높이·폭은 태그가 없으면 추정합니다.\n'
                    '© OpenStreetMap contributors (ODbL)\n'
                    'https://www.openstreetmap.org/copyright'
              : _city != null
              ? '${network!['city']} · OpenStreetMap 기반 도시 상세(역과 선로 주변)\n'
                    '${network!['station_and_connection_reference'] ?? ''}\n'
                    '© OpenStreetMap contributors (ODbL)\n'
                    '건물 높이와 도로 폭은 태그가 없으면 추정합니다.\n'
                    'https://www.openstreetmap.org/copyright'
              : !mapGeometry!.hasTileAtlas
              ? '${network!['city']} · 노선 및 역 정보\n'
                    '${network!['station_and_connection_reference']}\n\n'
                    '역 위치 © OpenStreetMap contributors (ODbL)\n'
                    'https://www.openstreetmap.org/copyright\n\n'
                    '역 사이 선로는 연결 관계를 나타내며 배경은 공통 지형 질감입니다.'
              : 'OpenFreeMap · © OpenMapTiles · Data from © OpenStreetMap contributors\n\n'
                    'OpenStreetMap (ODbL)\nhttps://www.openstreetmap.org/copyright\n\n'
                    'OpenMapTiles\nhttps://www.openmaptiles.org/\n\n'
                    'OpenFreeMap\nhttps://openfreemap.org/\n\n'
                    '배경: 2026-11-22 데이터 · 실제 역·선로 좌표 사용',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('닫기'),
          ),
        ],
      ),
    ));

  Future<void> _showBattleGuide({bool firstRun = false}) async {
    final before = _pause.backgroundCount;
    await _withDialogPause(() => showDialog<void>(
      context: context,
      barrierDismissible: !firstRun,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: Text(firstRun ? '첫 작전 안내' : '게임 방법'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const RuinsBanner(RuinsArt.terminal, height: 86),
              const SizedBox(height: 13),
              const Text(
                '실시간으로 진행되는 방어 작전입니다. 준비하는 동안에는 오른쪽 위 일시정지 버튼을 눌러 멈출 수 있어요.',
                style: TextStyle(color: mist, height: 1.5),
              ),
              const SizedBox(height: 18),
              _battleGuideStep(
                1,
                '역을 눌러 선택',
                '지도에서 역을 누르거나 역 찾기를 사용하세요. 건설 창이 열려 있는 동안 전투가 멈춥니다.',
              ),
              const SizedBox(height: 14),
              _battleGuideStep(
                2,
                '타워를 고르고 건설',
                '건설 비용은 한 기에 30코인입니다. 보유 코인은 화면 오른쪽 위에서 확인하세요.',
              ),
              const SizedBox(height: 14),
              _battleGuideStep(
                3,
                '${battle!.targetLabel} 방어',
                '감염체는 타워가 있는 역에서 멈춰 타워를 공격합니다. 타워가 부서지면 다시 목표역으로 이동해요. 두 손가락으로 확대하고 보스에 대비하세요.',
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: coal,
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
            child: _action(
              firstRun ? '작전 시작' : '확인',
              RuinsArt.terminal,
              () => Navigator.of(dialogContext).pop(),
              primary: true,
              arrow: true,
            ),
          ),
        ],
      ),
    ));
    if (!mounted) return;
    setState(() {
      widget.progress.hasSeenBattleGuide = true;
      if (firstRun) _pause.startFromGuide(before);
    });
    _syncSound();
    if (firstRun) {
      _focusStation(metersPerPixel: _mapMode.wants3d ? 1.25 : 2.4);
    }
  }

  Widget _battleGuideStep(int number, String title, String description) => Row(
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
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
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
            onPressed: () => Navigator.of(dialogContext).pop(BossReward.coins),
            child: const Row(
              children: [
                SizedBox(width: 51, child: RuinsBanner(RuinsArt.supply, height: 42)),
                SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('코인 +100'),
                    Text(
                      '타워 건설 자원 획득',
                      style: TextStyle(color: mist, fontSize: 12),
                    ),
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
                SizedBox(width: 51, child: RuinsBanner(RuinsArt.arsenal, height: 42)),
                SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('타워 화력 +25%'),
                    Text(
                      '이번 작전 동안 계속 적용',
                      style: TextStyle(color: mist, fontSize: 12),
                    ),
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
                SizedBox(
                  width: 51,
                  child: Opacity(
                    opacity: b.lives < 5 ? 1 : .45,
                    child: const RuinsBanner(RuinsArt.terminal, height: 42),
                  ),
                ),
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
      if (reward != null) {
        b.claimBossReward(reward);
        if (b.status == 'playing') _sound?.play('reward');
      }
      _finishIfNeeded();
      rewardDialogOpen = false;
    });
    _syncSound();
  }

  void selectAt(Offset point, {required double hitRadius}) {
    final station = game?.stationAt(point, radius: hitRadius);
    if (station == null || _suspended || battle?.status != 'playing') return;
    _tracking = null;
    setState(() => selected = station);
    showStationSheet();
  }

  Future<void> _confirmLeave() async {
    if (report != null || battle == null) {
      Navigator.of(context).pop();
      return;
    }
    if (stationDialogOpen || rewardDialogOpen ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final leave = await _withDialogPause(() => showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('작전을 종료할까요?'),
        content: const Text('현재 작전은 끝나며 이미 사용한 도전권은 돌아오지 않습니다.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('계속하기')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('작전 종료')),
        ],
      ),
    ));
    if (mounted && leave == true) Navigator.of(context).pop();
  }

  Future<void> _findStation() async {
    if (_suspended || battle?.status != 'playing') return;
    final id = await _withDialogPause(() => _pickStation(context));
    if (!mounted || id == null || _suspended || battle?.status != 'playing') return;
    setState(() => selected = id);
    _focusStation();
    await showStationSheet();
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
          clipBehavior: Clip.antiAlias,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: line),
          ),
          child: SizedBox(
            width: math.min(size.width - 48, 520),
            height: math.min(size.height * .68, 380),
            child: stationControls(context, modalSetState),
          ),
        ),
      ),
    ).whenComplete(() => stationDialogOpen = false);
  }

  Future<String?> _pickStation(BuildContext context) {
    final b = battle!;
    final stations = network!['stations'] as Map<String, dynamic>;
    final ids = stations.keys.toList()
      ..sort((x, y) => b.stationLabel(x).compareTo(b.stationLabel(y)));
    final lines = {
      for (final id in ids) id: (stations[id]['lines'] as List).join(' · '),
    };
    var results = ids;
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => Dialog(
          backgroundColor: panel,
          child: SizedBox(
            width: 420,
            height: 480,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: '역명 또는 노선 검색',
                      suffixIcon: IconButton(
                        tooltip: '닫기',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    onChanged: (text) {
                      final query = text.trim().toLowerCase();
                      update(() {
                        results = ids.where((id) {
                          final name = stations[id]['name'] as String;
                          final label = name.endsWith('역') ? name : '${name}역';
                          return label.toLowerCase().contains(query) ||
                              lines[id]!.toLowerCase().contains(query);
                        }).toList();
                      });
                    },
                  ),
                ),
                Expanded(
                  child: results.isEmpty
                      ? const Center(child: Text('검색 결과가 없습니다.'))
                      : ListView.builder(
                          itemCount: results.length,
                          itemBuilder: (context, index) {
                            final id = results[index];
                            return ListTile(
                              selected: id == selected,
                              title: Text(stations[id]['name'] as String),
                              subtitle: Text(lines[id]!),
                              trailing: id == b.targetStationId
                                  ? const Icon(Icons.flag, color: signal)
                                  : null,
                              onTap: () => Navigator.pop(context, id),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget stationControls(BuildContext context, StateSetter modalSetState) {
    final stations = network!['stations'] as Map<String, dynamic>;
    final b = battle!;
    final info = stations[selected] as Map<String, dynamic>;
    final ended = b.status != 'playing';
    final canBuild =
        !paused &&
        !ended &&
        !placements.containsKey(selected) &&
        placements.length < 12 &&
        b.coins >= 30;
    final installed = placements[selected];
    final buildLabel = placements.containsKey(selected)
        ? '${placements[selected]} 배치 완료'
        : placements.length >= 12
        ? '배치 한도 도달 · 12 / 12'
        : b.coins < 30
        ? '건설까지 ${30 - b.coins}코인 부족'
        : '$tower 건설 · 30코인';
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 64,
                      height: 48,
                      child: RuinsBanner(RuinsArt.terminal, height: 48),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            info['name'] as String,
                            style: const TextStyle(
                              fontSize: 24,
                              fontFamily: 'BlackHanSans',
                            ),
                          ),
                          Text(
                            '${(info['lines'] as List).join(' · ')}${selected == b.targetStationId ? ' · 방어 목표' : ''}',
                            style: const TextStyle(color: mist, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '지도로 돌아가기',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    IconButton(
                      tooltip: '다른 역 검색',
                      icon: const Icon(Icons.search),
                      onPressed: () async {
                        final id = await _pickStation(context);
                        if (id == null || !mounted || !context.mounted) return;
                        setState(() => selected = id);
                        _focusStation(keepZoom: true);
                        modalSetState(() {});
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '전투 일시정지 중 · 보유 ${b.coins}코인',
                  style: const TextStyle(color: mist),
                ),
                if (selected == b.targetStationId)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      '목표역 타워의 공격력은 일반역의 30%입니다.',
                      style: TextStyle(color: danger, fontSize: 11),
                    ),
                  ),
                const SizedBox(height: 14),
                if (installed != null) ...[
                  Row(
                    children: [
                      _TransparentTowerImage(
                        assetPath: towerAssetPath(installed),
                        width: 55,
                        height: 55,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('$installed · Lv.${widget.progress.levels[installed] ?? 1}'),
                            Text(
                              '내구도 ${b.towerHealth[selected]?.ceil() ?? 0} / ${Battle.towerMaxHealth.ceil()} · 사거리 ${b.towerRange(installed)}역',
                              style: const TextStyle(color: mist),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Row(
                    children: [
                      const Expanded(child: Eyebrow('배치할 타워')),
                      Text(
                        '${towers.length}종 사용 가능',
                        style: const TextStyle(color: mist, fontSize: 10),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 88,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: towers.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final name = towers[index];
                        final chosen = tower == name;
                        return Semantics(
                          selected: chosen,
                          button: true,
                          label: '$name 레벨 ${widget.progress.levels[name]}',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              setState(() => tower = name);
                              modalSetState(() {});
                            },
                            child: Container(
                              width: 115,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: chosen
                                    ? signal.withValues(alpha: .08)
                                    : coal,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: chosen ? signal : line,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                    towerRole(tower),
                    style: const TextStyle(color: mist, fontSize: 11),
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
            child: _action(
              installed != null ? '지도로 돌아가기' : buildLabel,
              installed != null ? RuinsArt.terminal : RuinsArt.arsenal,
              installed != null
                  ? () => Navigator.of(context).pop()
                  : canBuild
                  ? () {
                      final placed = b.place(selected, tower);
                      if (placed) {
                        _sound?.play('build');
                        setState(() {});
                        Navigator.of(context).pop();
                      }
                    }
                  : null,
              primary: true,
              arrow: true,
              size: 14,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (report != null) return _ReportPage(widget.progress, report!);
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
        leading: Navigator.of(context).canPop() ? BackButton(onPressed: _confirmLeave) : null,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('${stageRegionName(operationStage)} · ${b.targetLabel} 방어선'),
        ),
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
                                : b.bossesSpawned >=
                                      Battle.bossSpawnTimes.length
                                ? '최종 감염체 정리'
                                : 'BOSS ${b.bossesSpawned + 1}/4 출현까지',
                            color: b.bossSpawned ? danger : mist,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            b.bossSpawned
                                ? '00:${b.bossTimeRemaining.ceil().toString().padLeft(2, '0')}'
                                : b.bossesSpawned >=
                                      Battle.bossSpawnTimes.length
                                ? '진압 중'
                                : '00:${b.nextBossIn.ceil().toString().padLeft(2, '0')}',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: b.bossSpawned ? danger : ink,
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
                          ? (b.bossTimeRemaining / Battle.bossTimeLimit).clamp(
                              0.0,
                              1.0,
                            )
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
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  color:
                                      b.activeZombieCount >=
                                          Battle.zombieLimit * .8
                                      ? danger
                                      : mist,
                                ),
                              ),
                            ),
                            if (supportsCityView) _mapViewStatus(),
                            TextButton(
                              onPressed: _field ? showStationSheet : () => _focusStation(),
                              child: Text(_field ? '역 관리' : '역 확대', style: const TextStyle(fontSize: 11)),
                            ),
                            IconButton(
                              onPressed: _resetCamera,
                              tooltip: '전체 지도',
                              icon: const Icon(Icons.center_focus_strong, size: 19),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ClipRect(
                          key: mapViewportKey,
                          child: LayoutBuilder(
                            builder: (context, box) {
                              _checkMapLayout(box.biggest);
                              return Stack(
                            children: [
                              const Positioned.fill(child: ColoredBox(color: Color(0xff243530))),
                              Positioned.fill(
                                child: InteractiveViewer(
                                  transformationController: transform,
                                  onInteractionStart: (_) {
                                    _tracking = null;
                                    _lastGestureScale = transform.value.getMaxScaleOnAxis();
                                  },
                                  onInteractionUpdate: (event) {
                                    final next = transform.value.getMaxScaleOnAxis();
                                    if (next > _lastGestureScale) {
                                      _zoomToField(_lastGestureScale, event.localFocalPoint);
                                    }
                                    _lastGestureScale = next;
                                  },
                                  minScale: 1,
                                  maxScale: _maxMapScale,
                                  boundaryMargin: const EdgeInsets.all(80),
                                  child: Center(
                                    child: AspectRatio(
                                      aspectRatio:
                                          DaeguMapGeometry.mapWidth /
                                          DaeguMapGeometry.mapHeight,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          LayoutBuilder(
                                            builder: (context, box) => GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTapUp: _suspended || ended
                                                  ? null
                                                  : (event) => selectAt(
                                                      Offset(
                                                        event.localPosition.dx *
                                                            DaeguMapGeometry
                                                                .mapWidth /
                                                            box.maxWidth,
                                                        event.localPosition.dy *
                                                            DaeguMapGeometry
                                                                .mapHeight /
                                                            box.maxHeight,
                                                      ),
                                                      hitRadius:
                                                          26 *
                                                          DaeguMapGeometry
                                                              .mapWidth /
                                                          box.maxWidth /
                                                          transform.value
                                                              .getMaxScaleOnAxis(),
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
                              if (_city case final model?) _cityLayer(model),
                              if (_field && !ended) _fieldControls(),
                              _viewTools(b),
                              if (_cityReady && !ended)
                                Positioned(
                                  left: 8,
                                  bottom: 47,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (_field)
                                        if (_nearbyFight(b) case final String station)
                                          if (station != selected)
                                            _viewButton('교전 이동', Icons.gps_fixed, () => _watchFight(station)),
                                      if (_pilotField)
                                        _viewButton(
                                          _landmarkView
                                              ? '역 중심'
                                              : _banwoldangField
                                              ? '18번 출구 주변'
                                              : '출입구 보기',
                                          Icons.place_outlined,
                                          () => setState(() {
                                            _landmarkView = !_landmarkView;
                                            _orbit = _lift = 0;
                                            _lens = 1;
                                          }),
                                        ),
                                      _viewButton(
                                        _field ? '전술 지도' : '현장 시점',
                                        _field ? Icons.map_outlined : Icons.videocam_outlined,
                                        _toggleField,
                                      ),
                                    ],
                                  ),
                                ),
                              if (!_cityReady && game?.regionSurface != null)
                                const Positioned(
                                  left: 52,
                                  bottom: 7,
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(color: Color(0xd21b2624)),
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                                        child: Text(
                                          '© OpenStreetMap contributors',
                                          style: TextStyle(color: Colors.white, fontSize: 9),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                right: 8,
                                bottom: 44,
                                child: Column(
                                  children: [
                                    _mapZoomButton(Icons.add, '지도 확대', 1.35),
                                    const SizedBox(height: 4),
                                    _mapZoomButton(Icons.remove, '지도 축소', 1 / 1.35),
                                  ],
                                ),
                              ),
                              if (!_field) Positioned(right: 8, bottom: 12, child: _mapScaleBar()),
                              Positioned(
                                left: 4,
                                bottom: 0,
                                child: IconButton(
                                  onPressed: _showMapCredits,
                                  tooltip: '지도 출처',
                                  style: TextButton.styleFrom(
                                    backgroundColor: const Color(0xe6101720),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(
                                    Icons.info_outline_rounded,
                                    size: 16,
                                  ),
                                ),
                              ),
                              if (paused &&
                                  !ended &&
                                  !rewardDialogOpen &&
                                  widget.progress.hasSeenBattleGuide)
                                Positioned.fill(
                                  child: ColoredBox(
                                    color: const Color(0x990d1712),
                                    child: Center(
                                      child: SingleChildScrollView(
                                        padding: const EdgeInsets.all(16),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 420,
                                          ),
                                          child: GamePanel(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                const RuinsBanner(RuinsArt.command, height: 75),
                                                const SizedBox(height: 13),
                                                _section('작전 일시정지'),
                                                const SizedBox(height: 18),
                                                _action(
                                                  '전투 재개',
                                                  RuinsArt.terminal,
                                                  () => setState(
                                                    () => paused = false,
                                                  ),
                                                  primary: true,
                                                ),
                                                const SizedBox(height: 10),
                                                if (audioAvailable) ...[
                                                  _action(
                                                    '사운드 설정',
                                                    RuinsArt.radio,
                                                    () => Navigator.of(context).push(
                                                      MaterialPageRoute<void>(
                                                        builder: (_) => SettingsScreen(progress: widget.progress),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 10),
                                                ],
                                                _action(
                                                  '작전 나가기',
                                                  RuinsArt.entrance,
                                                  _confirmLeave,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                              );
                            },
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        child: Text(
                          _field
                              ? '드래그로 시점 회전 · 화면을 눌러 역 관리'
                              : supportsCityView && MediaQuery.sizeOf(context).width >= 650
                              ? 'F 역 찾기 · M 지도 전환 · C 현장 · + / − 확대 · 0 전체 · P 일시정지'
                              : '역을 누르거나 역 찾기로 타워 건설',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 10, color: mist),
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
  static const mapInk = Color(0xff222719);
  static const mapSignal = Color(0xff1b4025);
  static const mapMist = Color(0xff615c4d);
  static const mapDanger = Color(0xff993e13);

  DaeguGame(
    this.network,
    this.geometry,
    this.backgroundImage,
    this.selected,
    this.zoomScale,
    this.visibleMapRect,
    this.battle,
    this.towerImages,
    this.zombieImages, {
    this.regionSurface,
  });

  static const mapWidth = DaeguMapGeometry.mapWidth;
  static const mapHeight = DaeguMapGeometry.mapHeight;

  final Map<String, dynamic> network;
  final DaeguMapGeometry geometry;
  ui.Image? backgroundImage;
  final String Function() selected;
  final double Function() zoomScale;
  final Rect Function() visibleMapRect;
  final tileMap = DaeguTileMap();
  bool showingCity = false;
  Battle battle;
  final Map<String, ui.Image> towerImages;
  final Map<String, ui.Image> zombieImages;
  RegionSurface? regionSurface;
  Map<String, String> get placements => battle.placements;
  Map<String, Offset> get points => geometry.stationPoints;

  // Keep one stable path per elevation so tile borders never become rail ends.
  late final Map<String, Path> _rails = _collectRails();

  Map<String, Path> _collectRails() {
    final rails = <String, Path>{};
    for (final route in geometry.routePaths.values) {
      for (final entry in route.entries) {
        if (entry.value.computeMetrics().isEmpty) continue;
        rails
            .putIfAbsent(entry.key, Path.new)
            .addPath(entry.value, Offset.zero);
      }
    }
    return rails;
  }

  @override
  Color backgroundColor() => const Color(0x00000000);

  String? stationAt(Offset point, {required double radius}) =>
      geometry.nearestStation(point, radius: radius);

  ui.Picture? _railPicture;
  double? _railScale;
  double? _railZoom;
  ui.ImageShader? _ground;

  void disposeMap() {
    _railPicture?.dispose();
    _ground?.dispose();
    regionSurface?.dispose();
    tileMap.dispose();
  }

  void _drawRails(Canvas canvas, double objectZoom, double screenScale) {
    for (final type in const [
      'underground',
      'unknown',
      'surface',
      'elevated',
    ]) {
      final path = _rails[type];
      if (path != null) {
        _drawRailOverlay(
          canvas,
          path,
          type == 'underground' ? (geometry.hasTileAtlas ? .42 : .65) : 1,
          objectZoom,
          screenScale,
        );
      }
    }
  }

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
    // Leave space between parallel tracks on dense regional overviews.
    if (!geometry.hasTileAtlas &&
        screenScale * 1000 / geometry.metersPerUnit < 12) {
      final pen = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      canvas.drawPath(
        path,
        pen
          ..color = ballast.withValues(alpha: opacity)
          ..strokeWidth = 3.5 / screenScale,
      );
      canvas.drawPath(
        path,
        pen
          ..color = const Color(0xffe2c196).withValues(alpha: opacity)
          ..strokeWidth = 1.4 / screenScale,
      );
      return;
    }
    if (geometry.hasTileAtlas && screenScale / density >= .16) {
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
        for (
          var distance = 0.0;
          distance <= metric.length;
          distance += sleeperSpacing
        ) {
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
                ..color = const Color(0xff171512)
                    .withValues(alpha: .94 * opacity)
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
    final glass = Paint()
      ..color = const Color(0xff8da39f).withValues(alpha: .82);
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
    if (showingCity) return;
    super.render(canvas);
    canvas.save();
    canvas.scale(size.x / mapWidth, size.y / mapHeight);
    final zoom = zoomScale();
    final objectZoom = math.max(1.0, zoom / 2);
    final screenScale = size.x / mapWidth * zoom;
    if (screenScale <= 0) {
      canvas.restore();
      return;
    }
    const bounds = Rect.fromLTWH(0, 0, mapWidth, mapHeight);
    final ground = backgroundImage;
    if (ground != null) {
      canvas.drawImageRect(
        ground,
        Rect.fromLTWH(0, 0, ground.width.toDouble(), ground.height.toDouble()),
        bounds,
        Paint()..filterQuality = FilterQuality.high,
      );
    } else {
      canvas.drawRect(bounds, Paint()..color = const Color(0xff394e41));
    }
    var renderedDaeguTiles = false;
    if (geometry.hasTileAtlas) {
      renderedDaeguTiles = tileMap.render(
        canvas,
        visible: visibleMapRect(),
        mapWidth: mapWidth,
        screenPixelsPerUnit: screenScale,
      );
    } else if (ground != null) {
      // Anchor the detail texture to map metres so it stays put while panning.
      final unit = 1 / geometry.metersPerUnit;
      _ground ??= ui.ImageShader(
        ground,
        TileMode.mirror,
        TileMode.mirror,
        (Matrix4.identity()..scaleByDouble(unit, unit, 1, 1)).storage,
        filterQuality: FilterQuality.medium,
      );
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = _ground
          ..color = const Color(0x88ffffff),
      );
      canvas.drawRect(bounds, Paint()..color = const Color(0x650e1714));
    }
    if (!renderedDaeguTiles) {
      regionSurface?.render(canvas, bounds, visibleMapRect(), screenScale);
    }
    if (geometry.hasTileAtlas) {
      _drawRails(canvas, objectZoom, screenScale);
    } else {
      // Reuse the rails between frames. Panning does not change rail width.
      if (_railScale != screenScale || _railZoom != objectZoom) {
        _railPicture?.dispose();
        final recorder = ui.PictureRecorder();
        _drawRails(Canvas(recorder), objectZoom, screenScale);
        _railPicture = recorder.endRecording();
        _railScale = screenScale;
        _railZoom = objectZoom;
      }
      canvas.drawPicture(_railPicture!);
    }
    final visible = visibleMapRect().inflate(
      math.max(120 / screenScale, 120 / objectZoom),
    );
    if (zoom >= 3.5) {
      for (final entry in geometry.stationPoints.entries) {
        if (!visible.contains(entry.value)) continue;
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
    final positions = points.map(
      (name, point) => MapEntry(name, point * objectZoom),
    );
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
        delta =
            geometry.pointAlongConnection(from, to, 1) -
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
      canvas.drawPath(triangle, Paint()..color = mapDanger);
    }
    final zombieOverlayRects = <Rect>[];
    for (final zombie in battle.zombies) {
      if (battle.isHidden(zombie)) continue;
      final p = zombiePoint(zombie);
      final body = zombie.boss ? mapDanger : const Color(0xffd9edaa);
      final scale = (zombie.boss ? 2.6 : 2.0) * .7;
      final phase =
          battle.elapsed * (zombie.crawler ? 15 : 10) +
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
          zombieImages[zombie.boss
              ? 'boss'
              : zombie.crawler
              ? 'crawler'
              : 'commuter'];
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
        Paint()..color = mapMist.withValues(alpha: .13),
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
        canvas.drawRect(
          const Rect.fromLTWH(-3, -22, 2, 2),
          Paint()..color = mapInk,
        );
        canvas.drawRect(
          const Rect.fromLTWH(1, -22, 2, 2),
          Paint()..color = mapInk,
        );
      }
      canvas.restore();

      final healthWidth = (zombie.boss ? 34.0 : 24.0) * scale;
      final healthHeight = 4.0 * scale;
      final healthRect = Rect.fromCenter(
        center: Offset(spriteX, p.dy - bob - 54 * scale - 7 * scale),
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
      final normal = length == 0
          ? Offset.zero
          : Offset(-delta.dy / length, delta.dx / length);
      final t = shot.progress;
      final fade = (1 - t * .35).clamp(0, 1);
      final projectile = Offset.lerp(start, end, t)!;
      final muzzle = math.sin(t * math.pi).abs();
      canvas.drawCircle(
        start,
        2 + muzzle * 4,
        Paint()
          ..color = (shot.tower == '조명탄 발사대' ? const Color(0xffffa34c) : mapSignal)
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
            canvas.drawCircle(
              point,
              2.8,
              Paint()..color = const Color(0xffffe0a3),
            );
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
          canvas.drawCircle(
            projectile,
            5,
            Paint()..color = const Color(0xffd5fbff),
          );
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
          final point =
              start * (inverse * inverse) +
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
          canvas.drawCircle(
            projectile,
            4,
            Paint()..color = const Color(0xffd3ffe4),
          );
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
              ..color = mapSignal.withValues(alpha: .48 * fade)
              ..strokeWidth = 2
              ..strokeCap = StrokeCap.round,
          );
          canvas.drawCircle(
            projectile,
            3.5,
            Paint()..color = const Color(0xffefffa8),
          );
          break;
      }

      if (t > .78) {
        final impact = (1 - (t - .78) / .22).clamp(0, 1);
        canvas.drawCircle(
          end,
          5 + (1 - impact) * 12,
          Paint()
            ..color =
                (shot.tower == '전자기 교란기' ? const Color(0xff79e8ff) : mapSignal)
                    .withValues(alpha: .7 * impact)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
    final stationObstacleRects = <String, Rect>{};
    final stationEntries = positions.entries
        .where((entry) => visible.contains(points[entry.key]!))
        .toList();
    for (final entry in stationEntries) {
      final station = network['stations'][entry.key] as Map<String, dynamic>;
      final lines = station['lines'] as List;
      final radius = lines.length > 1
          ? 7.0
          : station['degree'] == 1
          ? 6.0
          : 4.5;
      var obstacle = Rect.fromCircle(center: entry.value, radius: radius + 7);
      if (placements.containsKey(entry.key)) {
        obstacle = obstacle.expandToInclude(
          Rect.fromLTWH(entry.value.dx - 34, entry.value.dy - 70, 68, 78),
        );
      }
      stationObstacleRects[entry.key] = obstacle;
    }
    final usedLabelRects = <Rect>[...zombieOverlayRects];
    int priority(String name) {
      final station = network['stations'][name] as Map<String, dynamic>;
      if (name == battle.targetStationId) return -1;
      if (name == selected()) return 0;
      if (placements.containsKey(name)) return 1;
      if ((station['lines'] as List).length > 1) return 2;
      if (station['degree'] == 1) return 3;
      return 4;
    }
    stationEntries.sort((a, b) => priority(a.key).compareTo(priority(b.key)));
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
      final p = entry.value;
      final stationLines = (station['lines'] as List).cast<String>();
      const stationColor = Color(0xffb5a184);
      final markerRadius = stationLines.length > 1
          ? 7.0
          : station['degree'] == 1
          ? 6.0
          : 4.5;
      if (entry.key == battle.targetStationId) {
        final pulse = 22 + math.sin(battle.elapsed * 3) * 3;
        canvas.drawCircle(
          p,
          pulse,
          Paint()..color = mapSignal.withValues(alpha: .08),
        );
        canvas.drawCircle(
          p,
          pulse,
          Paint()
            ..color = mapSignal.withValues(alpha: .6)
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
      canvas.drawCircle(p, markerRadius, Paint()..color = stationColor);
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
          Rect.fromCenter(center: p + const Offset(0, 1), width: 52, height: 8),
          Paint()
            ..color = const Color(0x66000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        canvas.drawOval(
          Rect.fromCenter(center: p, width: 38, height: 5),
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
              ..color = mapSignal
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
            ? mapSignal
            : healthRatio > .3
            ? const Color(0xffffc857)
            : mapDanger;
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

      final important = isSelected || placed != null ||
          entry.key == battle.targetStationId;
      final dense = points.length > 200;
      if (dense && !important && zoom < 4 &&
          stationLines.length < (zoom < 2 ? 3 : 2) &&
          !battle.origins.contains(entry.key)) {
        continue;
      }
      if (geometry.shouldShowStationName(entry.key)) {
        final name = battle.stationLabel(entry.key);
        final labelText = placed != null
            ? '$name · Lv.${battle.towerLevels[placed] ?? 1}'
            : name;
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
              fontFamily: 'Rail UI',
              fontSize: (important ? 12.0 :
                  geometry.hasTileAtlas ? labelPixels * .5 : math.min(11.0, labelPixels)) / renderScale,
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
          if (!important && !geometry.hasTileAtlas) {
            painter.dispose();
            continue;
          }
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
        if (labelRect != null) {
          usedLabelRects.add(labelRect);
          canvas.drawRRect(
            RRect.fromRectAndRadius(labelRect, const Radius.circular(2)),
            Paint()..color = const Color(0xe60b1116),
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(labelRect, const Radius.circular(2)),
            Paint()
              ..color = stationColor.withValues(alpha: .9)
              ..style = PaintingStyle.stroke
              ..strokeWidth = .75 / renderScale,
          );
          painter.paint(canvas, labelAt);
        }
        painter.dispose();
      }
    }
    canvas.restore();
  }
}
