part of '../main.dart';

const _cream = Color(0xfffff4db);
const _print = Color(0xff191d12);
const _rule = Color(0xffbca98b);
const _tiers = ['노멀', '중급', '고급', '하드코어'];
String _num(int n) => n.toString().padLeft(2, '0');
String _amount(int n) => n.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (m) => '${m[1]},',
);
String _target(int n) {
  final name = stageTargetStation(n);
  return name.endsWith('역') ? name : '${name}역';
}

String _place(int n) => '${stageRegionName(n)} · ${_target(n)}';
String _approach(int n) {
  const counts = [
    [2, 2, 3, 4, 3, 5, 3, 5],
    [2, 2, 4, 4, 4, 5, 3, 4],
    [2, 2, 4, 4, 4, 5, 4, 4],
    [2, 2, 4, 4, 4, 4, 4, 5],
  ];
  final count = counts[stageCampaign(n) - 1][(n - 1) % 8];
  return count == 2 ? '좌측 · 우측' : '다방면 ($count개)';
}

Widget _label(
  String value,
  double size, {
  Color color = _print,
  FontWeight weight = FontWeight.w800,
}) => FittedBox(
  fit: BoxFit.scaleDown,
  alignment: Alignment.centerLeft,
  child: Text(
    value,
    maxLines: 1,
    style: TextStyle(
      color: color,
      fontSize: size,
      fontWeight: weight,
      letterSpacing: -.4,
      height: 1.22,
    ),
  ),
);

Future<void> _push(BuildContext context, Widget screen) async {
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => screen));
}

// Original 1774 × 887 art board. Only illustration regions are painted.
// The same decoded image is shared by the four routes.
final Future<ui.Image> _sheet = () async {
  final buffer = await rootBundle.load('assets/ui/campaign.webp');
  final codec = await ui.instantiateImageCodec(
    buffer.buffer.asUint8List(buffer.offsetInBytes, buffer.lengthInBytes),
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}();

class _Art extends StatelessWidget {
  const _Art(this.region, {this.fit = BoxFit.fill});
  final Rect region;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) => FutureBuilder<ui.Image>(
    future: _sheet,
    builder: (context, snap) => snap.hasData
        ? CustomPaint(
            painter: _PrintArt(snap.requireData, region, fit),
            size: Size.infinite,
          )
        : const SizedBox.expand(),
  );
}

class _PrintArt extends CustomPainter {
  const _PrintArt(this.image, this.source, this.fit);
  final ui.Image image;
  final Rect source;
  final BoxFit fit;
  @override
  void paint(Canvas c, Size size) {
    final crop = applyBoxFit(fit, source.size, size);
    c.drawImageRect(
      image,
      Alignment.center.inscribe(crop.source, source),
      Alignment.center.inscribe(crop.destination, Offset.zero & size),
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(_PrintArt old) =>
      old.source != source || old.image != image || old.fit != fit;
}

class _Paper extends CustomPainter {
  const _Paper();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          radius: .78,
          colors: [Color(0xfffff4de), Color(0xfff4e6d0), Color(0xffe4ccb1)],
        ).createShader(rect),
    );
    final grain = math.Random(83);
    for (final color in [0x11905a21, 0x26fffceb]) {
      final points = List<Offset>.generate(
        (size.width * size.height / 10).floor(),
        (_) => Offset(
          grain.nextDouble() * size.width,
          grain.nextDouble() * size.height,
        ),
      );
      canvas.drawPoints(
        ui.PointMode.points,
        points,
        Paint()
          ..color = Color(color)
          ..strokeWidth = 1.25,
      );
    }
  }

  @override
  bool shouldRepaint(_Paper old) => false;
}

class _Page extends StatelessWidget {
  const _Page(this.content);
  final Widget Function(double height) content;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff213123),
    body: SafeArea(
      child: Center(
        child: LayoutBuilder(
          builder: (context, box) {
            // Preserve the portrait proportions while allowing short devices to scroll.
            final width = math.min(
              box.maxWidth,
              math.min(520.0, math.max(400.0, box.maxHeight * .60)),
            );
            final height = (box.maxHeight * 414 / width)
                .clamp(576.0, 890.0)
                .toDouble();
            return SizedBox(
              width: width,
              child: SingleChildScrollView(
                child: FittedBox(
                  fit: BoxFit.fitWidth,
                  child: SizedBox(
                    width: 414,
                    height: height,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const RepaintBoundary(
                          child: CustomPaint(painter: _Paper()),
                        ),
                        content(height),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

Widget _panel(
  Widget child, {
  double radius = 13,
  double pad = 10,
  bool raised = false,
}) => Container(
  padding: EdgeInsets.all(pad),
  decoration: BoxDecoration(
    color: const Color(0x86fff2dc),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: _rule),
    boxShadow: [
      const BoxShadow(
        color: Color(0x99fff9e6),
        offset: Offset(0, 1),
        blurRadius: 1,
      ),
      if (raised)
        const BoxShadow(
          color: Color(0x30291600),
          blurRadius: 8,
          offset: Offset(2, 5),
        ),
    ],
  ),
  child: child,
);

// The art board has cream ink on green buttons and dark ink on paper.
// Use the red channel as coverage to avoid drawing a rectangle around each glyph.
class _MenuGlyph extends StatelessWidget {
  const _MenuGlyph(this.region, {this.light = false, this.size = 26});
  final Rect region;
  final bool light;
  final double size;

  @override
  Widget build(BuildContext context) {
    final mask = light
        ? const ColorFilter.matrix([
            0,
            0,
            0,
            0,
            255,
            0,
            0,
            0,
            0,
            244,
            0,
            0,
            0,
            0,
            219,
            1.5,
            0,
            0,
            0,
            -90,
          ])
        : const ColorFilter.matrix([
            0,
            0,
            0,
            0,
            34,
            0,
            0,
            0,
            0,
            39,
            0,
            0,
            0,
            0,
            25,
            -1.5,
            0,
            0,
            1.294,
            0,
          ]);
    return SizedBox.square(
      dimension: size,
      child: ColorFiltered(
        colorFilter: mask,
        child: _Art(region, fit: BoxFit.contain),
      ),
    );
  }
}

Widget _action(
  String title,
  Widget icon,
  VoidCallback? press, {
  bool green = false,
  bool arrow = false,
  double size = 16,
  double height = 46,
}) => Semantics(
  button: true,
  enabled: press != null,
  child: SizedBox(
  height: height,
  child: DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: press == null
            ? const [Color(0xffcfc4af), Color(0xffb9ae97)]
            : green
            ? const [Color(0xff43613b), Color(0xff1a4023), Color(0xff11361d)]
            : const [Color(0xfffcf0db), Color(0xffeee0c6)],
      ),
      border: Border.all(color: green ? _cream : _rule, width: green ? 2 : 1),
      borderRadius: BorderRadius.circular(green ? 13 : 9),
      boxShadow: [
        BoxShadow(
          color: const Color(0x4c44331a),
          offset: const Offset(0, 2),
          blurRadius: green ? 5 : 2,
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: press,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: IconTheme(
                data: IconThemeData(
                  size: size * 1.35,
                  color: green ? _cream : ink,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    icon,
                    SizedBox(width: size * .4),
                    _label(
                      title,
                      size,
                      color: green ? _cream : _print,
                      weight: FontWeight.w900,
                    ),
                    if (arrow) ...[
                      const SizedBox(width: 7),
                      const Icon(Icons.keyboard_double_arrow_right_rounded),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
  ),
);

Widget _settings(BuildContext context, Progression p) => SizedBox(
  width: 88,
  child: _action(
    '설정',
    const Icon(Icons.settings),
    () => _push(context, SettingsScreen(progress: p)),
    height: 39,
    size: 15,
  ),
);
Widget _heading(
  BuildContext context,
  String title,
  String sub, [
  Progression? p,
]) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 18),
  child: Row(
    children: [
      const Icon(Icons.train_rounded, size: 44, color: signal),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label(title, 24, weight: FontWeight.w900),
            const SizedBox(height: 3),
            _label(sub, 14, weight: FontWeight.w600),
          ],
        ),
      ),
      if (p != null) ...[const SizedBox(width: 6), _settings(context, p)],
    ],
  ),
);

Widget _station(int n) => ClipRRect(
  borderRadius: BorderRadius.circular(9),
  child: Stack(
    fit: StackFit.expand,
    children: [
      const _Art(Rect.fromLTRB(975, 182, 1242, 322)),
      if (_target(n) != '화정역')
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                Positioned(
                  left: c.maxWidth * .416,
                  top: c.maxHeight * .10,
                  width: c.maxWidth * .40,
                  height: c.maxHeight * .39,
                  child: Transform.rotate(
                    angle: -.19,
                    child: ColoredBox(
                      color: const Color(0xff1b293a),
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Center(
                          child: _label(_target(n), 22, color: Colors.white),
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
Widget _line(
  IconData icon,
  String name,
  String value, {
  double font = 15,
  double split = 94,
  String? detail,
}) => Container(
  decoration: const BoxDecoration(
    border: Border(top: BorderSide(color: Color(0x756e593c), width: .7)),
  ),
  child: Row(
    children: [
      Icon(icon, size: font * 1.42, color: ink),
      const SizedBox(width: 7),
      SizedBox(
        width: split - font * 1.42 - 7,
        child: Align(
          alignment: Alignment.centerLeft,
          child: _label(name, font),
        ),
      ),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label(value, font),
            if (detail != null)
              _label(detail, font - 2, weight: FontWeight.w600),
          ],
        ),
      ),
    ],
  ),
);
Widget _section(IconData icon, String text, [String? note]) => Row(
  children: [
    Icon(icon, size: 25, color: signal),
    const SizedBox(width: 7),
    _label(text, 20),
    if (note != null) ...[const SizedBox(width: 6), _label(note, 13)],
  ],
);

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final progress = Progression();
  @override
  Widget build(BuildContext context) => _Page((h) {
    final compact = h < 725;
    final margin = compact ? 17.0 : 29.0;
    final foot = compact ? 126.0 : 167.0;
    final top = compact ? 48.0 : 60.0;
    final logo = math.min(195.0, (h - foot - top) * .39);
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: top,
          left: 0,
          right: 0,
          height: logo,
          child: Semantics(
            header: true,
            label: '최후의 환승역 · 전국 지하철 생존 방어',
            child: const _Art(Rect.fromLTRB(20, 76, 431, 271)),
          ),
        ),
        Positioned(
          top: top + logo - .5,
          bottom: foot - 58,
          left: 0,
          right: 0,
          child: const _Art(Rect.fromLTRB(20, 271, 431, 677)),
        ),
        Positioned(
          bottom: foot - 73,
          left: 0,
          right: 0,
          height: 104,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xfff4e6d0)],
                stops: [0, .85],
              ),
            ),
          ),
        ),
        Positioned(
          top: compact ? 7 : 17,
          right: 23,
          child: _settings(context, progress),
        ),
        Positioned(
          bottom: foot - (compact ? 48 : 54),
          left: 31,
          right: 31,
          child: _action(
            '방어 작전 시작',
            const Icon(Icons.train_rounded),
            () => _push(context, MainMenu(progress: progress)),
            green: true,
            arrow: true,
            size: 29,
            height: compact ? 59 : 74,
          ),
        ),
        Positioned(
          bottom: margin,
          left: 19,
          right: 19,
          child: Row(
            children: [
              for (final item in [
                (Icons.menu_book, '작전 기록'),
                (Icons.military_tech, '업적'),
                (Icons.bar_chart, '통계'),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: _action(
                      item.$2,
                      Icon(item.$1),
                      () => _info(context, progress, item.$2),
                      size: 16,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  });
}

class MainMenu extends StatefulWidget {
  const MainMenu({super.key, required this.progress});
  final Progression progress;
  @override
  State<MainMenu> createState() => _MainMenuState();
}

class _MainMenuState extends State<MainMenu> {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    var previous = widget.progress.tickets;
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (previous != widget.progress.tickets && mounted)
        setState(() {
          previous = widget.progress.tickets;
        });
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> open(Widget page) async {
    await _push(context, page);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    final n = p.stage;
    final tier = stageCampaign(n) - 1;
    final index = (n - 1) % 40 + 1;
    void arsenal() => open(UpgradeScreen(progress: p));
    void prepare() => open(StageScreen(progress: p));
    return _Page((h) {
      final short = h < 735;
      final gap = SizedBox(height: short ? 12 : 20);
      return Padding(
        padding: EdgeInsets.symmetric(vertical: short ? 6 : 17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading(context, '작전 본부', '지하철 방어 작전을 총괄하는 작전 사령실', p),
            SizedBox(height: short ? 7 : 19),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: short ? 42 : 49,
                      child: Row(
                        children: [
                          Expanded(
                            flex: 48,
                            child: _panel(
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  const SizedBox(
                                    width: 29,
                                    height: 27,
                                    child: _Art(
                                      Rect.fromLTRB(486, 116, 516, 144),
                                    ),
                                  ),
                                  _label('코인', 16),
                                  Flexible(
                                    child: _label(
                                      _amount(p.coins),
                                      19,
                                      color: signal,
                                    ),
                                  ),
                                ],
                              ),
                              pad: 5,
                              radius: 10,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 52,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () => _info(context, p, '보급'),
                              child: _panel(
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    const SizedBox(
                                      width: 32,
                                      height: 26,
                                      child: _Art(
                                        Rect.fromLTRB(667, 115, 701, 144),
                                      ),
                                    ),
                                    _label('도전권', 16),
                                    _label(
                                      '${p.tickets} / ${Progression.maxTickets}',
                                      18,
                                    ),
                                    const Icon(Icons.info_outline, size: 20),
                                  ],
                                ),
                                pad: 4,
                                radius: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    gap,
                    Expanded(
                      flex: 146,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const ColoredBox(color: _print),
                            const Align(
                              alignment: Alignment.centerRight,
                              child: FractionallySizedBox(
                                widthFactor: .68,
                                heightFactor: 1,
                                child: _Art(
                                  Rect.fromLTRB(653, 168, 863, 312),
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xff22261f),
                                    Color(0xff22261f),
                                    Colors.transparent,
                                  ],
                                  stops: [0, .32, .63],
                                ),
                              ),
                            ),
                            Positioned(
                              left: 21,
                              top: 8,
                              bottom: 8,
                              child: FittedBox(
                                alignment: Alignment.centerLeft,
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 15,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: _cream),
                                      ),
                                      child: _label(
                                        p.complete ? '전 작전 완료' : '현재 난이도',
                                        16,
                                        color: _cream,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    _label(
                                      _tiers[tier],
                                      39,
                                      color: Colors.white,
                                      weight: FontWeight.w900,
                                    ),
                                    const SizedBox(
                                      width: 160,
                                      child: Divider(
                                        height: 9,
                                        color: Colors.white70,
                                      ),
                                    ),
                                    _label(
                                      'STAGE ${_num(n)} / 160',
                                      22,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    gap,
                    Expanded(
                      flex: 224,
                      child: GestureDetector(
                        onTap: prepare,
                        child: _panel(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _section(
                                Icons.gps_fixed,
                                p.complete ? '최종 작전' : '다음 작전',
                                p.complete ? '(완료)' : '(현재 스테이지)',
                              ),
                              const Divider(height: 10, color: line),
                              Expanded(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      flex: 41,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(9),
                                        child: FittedBox(
                                          fit: BoxFit.cover,
                                          alignment: const Alignment(.42, -.5),
                                          child: SizedBox(
                                            width: 267,
                                            height: 140,
                                            child: _station(n),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      flex: 59,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: _label(
                                              '${_place(n)} 방어',
                                              21,
                                            ),
                                          ),
                                          Expanded(
                                            child: _line(
                                              Icons.train,
                                              '목표 역',
                                              _target(n),
                                              split: 82,
                                            ),
                                          ),
                                          Expanded(
                                            child: _line(
                                              Icons.swap_horiz,
                                              '진입 방향',
                                              _approach(n),
                                              split: 82,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: short ? 4 : 11),
                              Row(
                                children: [
                                  Expanded(
                                    child: _label('${_tiers[tier]} 진행도', 15),
                                  ),
                                  _label('$index / 40', 16),
                                ],
                              ),
                              const SizedBox(height: 5),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(9),
                                child: LinearProgressIndicator(
                                  value: index / 40,
                                  minHeight: short ? 8 : 14,
                                  color: signal,
                                  backgroundColor: line,
                                ),
                              ),
                            ],
                          ),
                          pad: short ? 7 : 12,
                        ),
                      ),
                    ),
                    gap,
                    Row(
                      children: [
                        Expanded(
                          child: _action(
                            '작전 준비',
                            const _MenuGlyph(
                              Rect.fromLTRB(500, 706, 539, 743),
                              light: true,
                              size: 39,
                            ),
                            prepare,
                            green: true,
                            size: 21,
                            height: short ? 58 : 70,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _action(
                            '타워 무기고',
                            const _MenuGlyph(
                              Rect.fromLTRB(700, 706, 739, 743),
                              light: true,
                              size: 39,
                            ),
                            arsenal,
                            green: true,
                            size: 21,
                            height: short ? 58 : 70,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: short ? 14 : 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      child: _panel(
                        SizedBox(
                          height: short ? 54 : 61,
                          child: Row(
                            children: [
                              for (final item in [
                                (
                                  const Icon(
                                    Icons.home,
                                    size: 24,
                                    color: _cream,
                                  ),
                                  '작전 본부',
                                ),
                                (
                                  const _MenuGlyph(
                                    Rect.fromLTRB(608, 792, 635, 820),
                                  ),
                                  '타워 연구',
                                ),
                                (
                                  const _MenuGlyph(
                                    Rect.fromLTRB(701, 793, 730, 820),
                                  ),
                                  '보급',
                                ),
                                (
                                  const Icon(
                                    Icons.groups,
                                    size: 24,
                                    color: ink,
                                  ),
                                  '대원',
                                ),
                              ])
                                Expanded(
                                  child: Material(
                                    color: item.$2 == '작전 본부'
                                        ? signal
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                    child: InkWell(
                                      onTap: item.$2 == '작전 본부'
                                          ? null
                                          : item.$2 == '타워 연구'
                                          ? arsenal
                                          : () => _info(context, p, item.$2),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          item.$1,
                                          _label(
                                            item.$2,
                                            13,
                                            color: item.$2 == '작전 본부'
                                                ? _cream
                                                : ink,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        pad: 2,
                        radius: 9,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class StageScreen extends StatefulWidget {
  const StageScreen({super.key, required this.progress});
  final Progression progress;

  @override
  State<StageScreen> createState() => _StageScreenState();
}

class _StageScreenState extends State<StageScreen> {
  Progression get p => widget.progress;
  late int visible = p.stage;
  // Edge slots keep the first and last briefings centered.
  late final pages = PageController(
    initialPage: visible,
    viewportFraction: .73,
  );
  bool busy = false;
  Timer? refill;
  @override
  void initState() {
    super.initState();
    refreshAfterCharge();
  }

  void refreshAfterCharge() {
    refill?.cancel();
    if (p.tickets == 0)
      refill = Timer(p.remaining + const Duration(seconds: 1), () {
        if (mounted) setState(() {});
      });
  }

  @override
  void dispose() {
    refill?.cancel();
    pages.dispose();
    super.dispose();
  }

  void change(int n) {
    if (n >= 1 && n <= 160)
      pages.animateToPage(
        n,
        duration: const Duration(milliseconds: 230),
        curve: Curves.easeOut,
      );
  }

  Future<void> enter() async {
    if (busy) return;
    if (p.complete) {
      Navigator.pop(context);
      return;
    }
    if (p.stage != visible) {
      pages.jumpToPage(p.stage);
      return;
    }
    if (p.tickets == 0) {
      await _info(context, p, '보급');
      if (mounted) setState(() {});
      return;
    }
    setState(() => busy = true);
    await _push(context, MapScreen(progress: p, stage: visible));
    if (!mounted) return;
    if (p.complete) {
      Navigator.pop(context);
      return;
    }
    refreshAfterCharge();
    setState(() {
      busy = false;
      visible = p.stage;
    });
    pages.jumpToPage(visible);
  }

  KeyEventResult _browseStages(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent || busy || ModalRoute.of(context)?.isCurrent != true) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        change(visible - 1);
      case LogicalKeyboardKey.arrowRight:
        change(visible + 1);
      case LogicalKeyboardKey.home:
        change(p.stage);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    autofocus: true,
    onKeyEvent: _browseStages,
    child: _Page((h) {
    final compact = h < 725;
    final active = visible == p.stage && !p.complete;
    return Padding(
      padding: EdgeInsets.only(
        top: compact ? 8 : 20,
        bottom: compact ? 10 : 28,
      ),
      child: Column(
        children: [
          _heading(context, '작전 준비', '스테이지 정보를 확인하고 출전하세요.', p),
          SizedBox(height: compact ? 7 : 22),
          Expanded(
            child: PageView.builder(
              controller: pages,
              itemCount: 162,
              onPageChanged: (i) {
                if (i == 0 || i == 161) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && pages.hasClients) change(i == 0 ? 1 : 160);
                  });
                  return;
                }
                setState(() => visible = i);
              },
              itemBuilder: (context, i) {
                final edge = i == 0 || i == 161;
                final focus = i == visible;
                final current = i == p.stage && !p.complete;
                final cleared = i < p.stage || p.complete;
                final n = i.clamp(1, 160).toInt();
                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: focus
                        ? 5
                        : compact
                        ? 30
                        : 52,
                  ),
                  child: GestureDetector(
                    onTap: focus || edge ? null : () => change(n),
                    child: Opacity(
                      opacity: focus ? 1 : .62,
                      child: _panel(
                        focus
                            ? _brief(n, current, cleared, compact)
                            : Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  for (var side = 0; side < 2; side++)
                                    SizedBox(
                                      width: 40,
                                      child: Column(
                                        children: [
                                          _label('STAGE', 12),
                                          _label(
                                            edge
                                                ? (i == 0 ? '이전' : '종료')
                                                : _num(n),
                                            18,
                                          ),
                                          const SizedBox(height: 10),
                                          Expanded(
                                            child: Opacity(
                                              opacity: .65,
                                              child: const _Art(
                                                Rect.fromLTRB(
                                                  979,
                                                  184,
                                                  1087,
                                                  320,
                                                ),
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          if (!edge) ...[
                                            Icon(
                                              cleared
                                                  ? Icons.check_circle
                                                  : current
                                                  ? Icons.train
                                                  : Icons.lock,
                                              size: 26,
                                            ),
                                            _label(
                                              cleared
                                                  ? '완료'
                                                  : current
                                                  ? '현재'
                                                  : '잠김',
                                              14,
                                            ),
                                          ],
                                          const Spacer(),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                        pad: focus ? 10 : 6,
                        raised: true,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: visible == 1 ? null : () => change(visible - 1),
                tooltip: '이전 작전',
                icon: const Icon(Icons.chevron_left),
              ),
              for (int i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: CircleAvatar(
                    radius: 5,
                    backgroundColor: i == (visible - 1) % 3 ? signal : line,
                  ),
                ),
              IconButton(
                onPressed: visible == 160 ? null : () => change(visible + 1),
                tooltip: '다음 작전',
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          if (!compact) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.swipe_outlined, size: 30),
                const SizedBox(width: 10),
                _label('좌우로 스와이프하여 스테이지를 확인하세요.', 15),
              ],
            ),
            const SizedBox(height: 15),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: danger, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label(
                        p.complete
                            ? '전국 방어 작전을 모두 완료했습니다.'
                            : '현재 스테이지만 출전할 수 있습니다.',
                        14,
                        color: danger,
                      ),
                      if (!p.complete)
                        _label(
                          p.stage == 160
                              ? '마지막 방어 작전입니다.'
                              : '다음 스테이지(STAGE ${_num(p.stage + 1)})는 클리어 후 해제됩니다.',
                          13,
                          color: danger,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 10 : 29),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Row(
              children: [
                SizedBox(
                  width: 91,
                  child: _action(
                    '뒤로',
                    const Icon(Icons.arrow_back),
                    () => Navigator.pop(context),
                    height: 50,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: _action(
                    p.complete
                        ? '작전 본부'
                        : !active
                        ? '현재 작전으로'
                        : p.tickets == 0
                        ? '도전권 확인'
                        : '현재 작전 출전',
                    const Icon(Icons.train),
                    busy ? null : enter,
                    green: true,
                    arrow: true,
                    size: 23,
                    height: compact ? 52 : 61,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    }),
  );
  Widget _brief(int n, bool current, bool cleared, bool compact) {
    final times = Battle.bossSpawnTimes.map((t) => t.toInt()).join(' / ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: compact ? 39 : 51,
          child: Row(
            children: [
              Expanded(
                child: ClipPath(
                  clipper: const _TicketCut(),
                  child: ColoredBox(
                    color: signal,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Center(
                        child: _label('STAGE ${_num(n)}', 22, color: _cream),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              SizedBox(
                width: 109,
                child: _panel(
                  Center(
                    child: Text(
                      current
                          ? '현재 스테이지\n(출전 가능)'
                          : cleared
                          ? '작전 완료'
                          : '잠김',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: compact ? 12 : 14,
                        color: current ? danger : ink,
                        fontWeight: FontWeight.w900,
                        height: 1.15,
                      ),
                    ),
                  ),
                  pad: 1,
                  radius: 9,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(flex: 39, child: _station(n)),
        Expanded(
          flex: 12,
          child: Align(
            alignment: Alignment.centerLeft,
            child: _label(
              _place(n),
              compact ? 21 : 26,
              weight: FontWeight.w900,
            ),
          ),
        ),
        Expanded(
          flex: 10,
          child: _line(Icons.train, '목표 역', _target(n), split: 117),
        ),
        Expanded(
          flex: 10,
          child: _line(
            Icons.swap_horiz,
            '진입 방향',
            _approach(n) + (n % 8 == 1 || n % 8 == 2 ? ' (2개)' : ''),
            split: 117,
          ),
        ),
        Expanded(
          flex: 10,
          child: _line(
            Icons.bar_chart,
            '난이도',
            _tiers[stageCampaign(n) - 1],
            split: 117,
          ),
        ),
        Expanded(
          flex: 15,
          child: _line(
            Icons.timeline,
            '웨이브 예측',
            '보스 ${Battle.bossSpawnTimes.length}회',
            detail: '$times초',
            split: 117,
          ),
        ),
        Expanded(
          flex: 15,
          child: _line(
            Icons.cell_tower,
            '타워 조건',
            '역당 1기 · 최대 12기',
            detail: '건설 비용 30코인',
            split: 117,
          ),
        ),
      ],
    );
  }
}

class _TicketCut extends CustomClipper<Path> {
  const _TicketCut();
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width - 21, s.height)
    ..lineTo(0, s.height)
    ..close();
  @override
  bool shouldReclip(_TicketCut old) => false;
}

class _ReportPage extends StatelessWidget {
  const _ReportPage(this.p, this.report);
  final Progression p;
  final OperationReport report;
  @override
  Widget build(BuildContext context) => _Page((h) {
    final won = report.won;
    final last = won && report.stage == 160;
    final n = p.stage;
    final compact = h < 725;
    final gap = SizedBox(height: compact ? 10 : 21);
    return Padding(
      padding: EdgeInsets.only(
        top: compact ? 10 : 20,
        bottom: compact ? 10 : 31,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(context, '작전 결과', won ? '스테이지 작전이 완료되었습니다.' : report.reason),
          gap,
          Expanded(
            flex: 190,
            child: Semantics(
              label: won ? '작전 완료' : '방어 실패',
              header: true,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: won
                    ? const _Art(Rect.fromLTRB(1344, 108, 1754, 295))
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          const _Art(
                            Rect.fromLTRB(653, 169, 862, 310),
                            fit: BoxFit.cover,
                          ),
                          const ColoredBox(color: Color(0x99280f08)),
                          Center(child: _label('방어 실패', 46, color: _cream)),
                        ],
                      ),
              ),
            ),
          ),
          Expanded(
            flex: 385,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Expanded(
                    flex: 124,
                    child: _panel(
                      Column(
                        children: [
                          _section(Icons.gps_fixed, '작전 보상'),
                          const SizedBox(height: 4),
                          Expanded(
                            child: _panel(
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  const SizedBox(
                                    width: 38,
                                    height: 38,
                                    child: _Art(
                                      Rect.fromLTRB(1395, 369, 1436, 410),
                                    ),
                                  ),
                                  _label('코인 획득', 19),
                                  const VerticalDivider(color: line),
                                  Flexible(
                                    child: _label(
                                      '+ ${_amount(report.earned)}',
                                      compact ? 25 : 34,
                                      color: danger,
                                    ),
                                  ),
                                ],
                              ),
                              pad: 3,
                            ),
                          ),
                        ],
                      ),
                      pad: compact ? 6 : 10,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: _section(
                      Icons.keyboard_double_arrow_right,
                      last
                          ? '전국 작전 완료'
                          : won
                          ? '다음 스테이지'
                          : '재도전',
                    ),
                  ),
                  Expanded(
                    flex: 180,
                    child: _panel(
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 46, child: _station(n)),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 54,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: signal,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  child: _label(
                                    'STAGE ${_num(n)}',
                                    15,
                                    color: _cream,
                                  ),
                                ),
                                Expanded(child: _label(_place(n), 22)),
                                Expanded(
                                  child: _line(
                                    Icons.train,
                                    '목표 역',
                                    _target(n),
                                    split: 85,
                                    font: 14,
                                  ),
                                ),
                                Expanded(
                                  child: _line(
                                    Icons.swap_horiz,
                                    '진입 방향',
                                    _approach(n),
                                    split: 85,
                                    font: 14,
                                  ),
                                ),
                                Expanded(
                                  child: _line(
                                    Icons.bar_chart,
                                    '난이도',
                                    _tiers[stageCampaign(n) - 1],
                                    split: 85,
                                    font: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      pad: compact ? 6 : 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
          gap,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 21),
            child: _action(
              last
                  ? '작전 본부'
                  : won
                  ? '다음 스테이지'
                  : '재도전 준비',
              const Icon(Icons.train),
              () => Navigator.pop(context),
              green: true,
              arrow: true,
              size: 27,
              height: compact ? 54 : 68,
            ),
          ),
          gap,
          Center(
            child: SizedBox(
              width: 226,
              child: _action(
                '작전 기록 보기',
                const Icon(Icons.assignment_outlined),
                () => _info(context, p, '작전 기록'),
              ),
            ),
          ),
        ],
      ),
    );
  });
}

Future<void> _info(BuildContext context, Progression p, String name) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w900)),
      content: SizedBox(
        width: 364,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (name == '보급')
                _Supply(p)
              else if (name == '작전 기록') ...[
                if (p.history.isEmpty)
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.menu_book_outlined, color: mist),
                    title: Text('아직 작전 기록이 없습니다.'),
                    subtitle: Text('첫 작전을 마치면 결과, 보스 격파 수, 보상이 표시됩니다.'),
                  ),
                for (final r in p.history)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      r.won ? Icons.verified : Icons.cancel,
                      color: r.won ? signal : danger,
                    ),
                    title: Text('${r.won ? '성공' : '실패'} · ${_num(r.stage)} · ${_place(r.stage)}'),
                    subtitle: Text(
                      '${r.reason}\n보스 ${r.bosses} · 내구도 ${r.lives}/5 · +${r.earned}코인',
                    ),
                  ),
              ] else if (name == '업적') ...[
                for (final goal in [
                  (1, '첫 방어 성공'),
                  (40, '노멀 완료'),
                  (80, '중급 완료'),
                  (120, '고급 완료'),
                  (160, '전국 철도 수호자'),
                ])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      p.stage > goal.$1 || p.complete
                          ? Icons.military_tech
                          : Icons.lock_outline,
                    ),
                    title: Text(goal.$2),
                    subtitle: Text('${p.stage > goal.$1 || p.complete ? '달성' : '미달성'} · STAGE ${_num(goal.$1)} 클리어'),
                  ),
              ] else if (name == '통계') ...[
                Text(
                  '전투 ${p.history.length}회  ·  승리 ${p.history.where((r) => r.won).length}회',
                ),
                Text(
                  '보스 처치 ${p.history.fold<int>(0, (sum, r) => sum + r.bosses)}회',
                ),
                Text(
                  '누적 획득 ${_amount(p.history.fold<int>(0, (sum, r) => sum + r.earned))}코인',
                ),
              ] else ...[
                const Text('방어 대원 · 운용 중인 타워'),
                for (final e in p.levels.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(towerIcon(e.key)),
                    title: Text('${e.key}  Lv.${e.value}'),
                    subtitle: Text(towerRole(e.key)),
                  ),
              ],
              const SizedBox(height: 15),
              const Text(
                '현재 접속 중인 기록만 표시됩니다.',
                style: TextStyle(color: mist, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('닫기'),
        ),
      ],
    ),
  );
}

class _Supply extends StatelessWidget {
  const _Supply(this.progress);
  final Progression progress;
  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
    stream: Stream.periodic(const Duration(seconds: 1), (i) => i),
    builder: (context, snap) {
      final count = progress.tickets;
      final left = progress.remaining.inSeconds;
      return Text(
        '보유 코인  ${_amount(progress.coins)}\n도전권  $count / ${Progression.maxTickets}\n\n출전하면 1장을 사용합니다. 10분마다 1장씩 충전됩니다.\n${count == Progression.maxTickets ? "충전 완료" : "다음 충전  ${_num(left ~/ 60)}:${_num(left % 60)}"}',
      );
    },
  );
}
