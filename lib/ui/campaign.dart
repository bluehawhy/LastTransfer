part of '../main.dart';

const _cream = ink;
const _print = ink;
const _rule = line;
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

class _RuinsBackdrop extends StatelessWidget {
  const _RuinsBackdrop({this.illustrate = true});
  final bool illustrate;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: coal),
      if (illustrate)
        const Opacity(opacity: .34, child: RuinsImage(RuinsArt.command)),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x55151918), Color(0xca151918), coal],
            stops: [0, .51, 1],
          ),
        ),
      ),
    ],
  );
}

class _Page extends StatelessWidget {
  const _Page(this.content);
  final Widget Function(double height) content;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        const _RuinsBackdrop(),
        SafeArea(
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
                            const _RuinsBackdrop(illustrate: false),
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
      ],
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
    color: panel,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: _rule),
    boxShadow: [
      if (raised)
        const BoxShadow(
          color: Color(0x66000000),
          blurRadius: 10,
          offset: Offset(1, 4),
        ),
    ],
  ),
  child: child,
);

Widget _action(
  String title,
  RuinsArt? art,
  VoidCallback? press, {
  bool primary = false,
  bool arrow = false,
  double size = 16,
  double height = 54,
}) {
  final shape = BorderRadius.circular(8);
  return SizedBox(
    height: height,
    child: Semantics(
      container: true,
      button: true,
      enabled: press != null,
      label: title,
      onTap: press,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: shape,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: panel),
            if (art != null)
              Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: .66,
                  heightFactor: 1,
                  child: Opacity(
                    opacity: press == null ? .34 : 1,
                    child: RuinsImage(art),
                  ),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: shape,
                border: Border.all(
                  color: primary && press != null ? signal : line,
                ),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xff1c211e),
                    Color(0xf01c211e),
                    Color(0x30141816),
                  ],
                  stops: [0, .47, 1],
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: press,
                borderRadius: shape,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: arrow ? 14 : 9),
                  child: Row(
                    children: [
                      Expanded(
                        child: _label(
                          title,
                          size,
                          color: press == null
                              ? mist
                              : primary
                              ? signal
                              : ink,
                          weight: FontWeight.w900,
                        ),
                      ),
                      if (arrow)
                        Icon(
                          Icons.chevron_right_rounded,
                          color: press == null ? mist : signal,
                          size: 25,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

RuinsArt _subjectArt(String title) => switch (title) {
  '설정' || '사운드 설정' => RuinsArt.radio,
  '작전 기록' => RuinsArt.archive,
  '업적' => RuinsArt.medal,
  '통계' => RuinsArt.signalBox,
  '보급' => RuinsArt.supply,
  '대원' => RuinsArt.crew,
  '타워 연구' || '타워 무기고' => RuinsArt.arsenal,
  _ => RuinsArt.command,
};

Widget _settings(BuildContext context, Progression p) => SizedBox(
  width: 93,
  child: _action(
    '설정',
    RuinsArt.radio,
    () => _push(context, SettingsScreen(progress: p)),
    height: 58,
    size: 14,
  ),
);

Widget _heading(
  BuildContext context,
  String title,
  String sub, [
  Progression? p,
  VoidCallback? goBack,
]) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 14),
  child: Row(
    children: [
      if (goBack != null)
        IconButton(
          tooltip: '뒤로',
          icon: const Icon(Icons.arrow_back),
          onPressed: goBack,
          style: IconButton.styleFrom(
            fixedSize: const Size.square(48),
            foregroundColor: signal,
            backgroundColor: panel,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        )
      else
        const SizedBox(
          width: 58,
          height: 48,
          child: RuinsBanner(RuinsArt.command, height: 48),
        ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: _label(title, 24, weight: FontWeight.w900),
            ),
            const SizedBox(height: 3),
            _label(sub, 13, color: mist, weight: FontWeight.w600),
          ],
        ),
      ),
      if (p != null) ...[const SizedBox(width: 6), _settings(context, p)],
    ],
  ),
);

Widget _station(int n) => ClipRRect(
  borderRadius: BorderRadius.circular(8),
  child: Stack(
    fit: StackFit.expand,
    children: [
      const RuinsImage(
        RuinsArt.terminal,
        fallback: _Art(Rect.fromLTRB(975, 182, 1242, 322), fit: BoxFit.cover),
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Color(0xd0101614)],
            stops: [.45, 1],
          ),
        ),
      ),
      Positioned(
        left: 8,
        right: 8,
        bottom: 7,
        child: _label(_target(n), 17, color: ink),
      ),
    ],
  ),
);
Widget _line(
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
      SizedBox(
        width: split,
        child: Align(
          alignment: Alignment.centerLeft,
          child: _label(name, font, color: mist),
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
Widget _section(String text, [String? note]) => Row(
  children: [
    Container(width: 3, height: 17, color: signal),
    const SizedBox(width: 8),
    Flexible(child: Semantics(header: true, child: _label(text, 20))),
    if (note != null) ...[
      const SizedBox(width: 6),
      Flexible(child: _label(note, 13, color: mist)),
    ],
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
    return Stack(
      fit: StackFit.expand,
      children: [
        const RuinsImage(
          RuinsArt.entrance,
          alignment: Alignment(0, -.15),
          fallback: _Art(Rect.fromLTRB(20, 271, 431, 677), fit: BoxFit.cover),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xcc101714),
                Color(0x55101513),
                Colors.transparent,
                Color(0xe5141816),
                coal,
              ],
              stops: [0, .23, .45, .80, 1],
            ),
          ),
        ),
        Positioned(
          top: 10,
          left: 22,
          right: 16,
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'LAST TRANSFER  /  01',
                  style: TextStyle(
                    color: signal,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
              ),
              _settings(context, progress),
            ],
          ),
        ),
        Positioned(
          top: math.max(61, h * .12),
          left: 22,
          right: 16,
          child: Semantics(
            header: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '최후의 환승역',
                  style: TextStyle(
                    color: ink,
                    fontFamily: 'BlackHanSans',
                    fontSize: h < 660 ? 49 : 56,
                    height: 1.06,
                    shadows: const [
                      Shadow(
                        color: Colors.black,
                        blurRadius: 14,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  '끊긴 도시, 남겨진 지하철 방어선.',
                  style: TextStyle(
                    color: Color(0xfff0ddba),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          bottom: 18,
          left: 16,
          right: 16,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 7),
                child: _label('전국 8개 권역  /  160개 방어 작전', 13, color: mist),
              ),
              _action(
                '방어 작전 시작',
                RuinsArt.terminal,
                () => _push(context, MainMenu(progress: progress)),
                primary: true,
                arrow: true,
                size: 25,
                height: 67,
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  for (final item in ['작전 기록', '업적', '통계']) ...[
                    if (item != '작전 기록') const SizedBox(width: 7),
                    Expanded(
                      child: _action(
                        item,
                        _subjectArt(item),
                        () => _info(context, progress, item),
                        size: 15,
                        height: 58,
                      ),
                    ),
                  ],
                ],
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
            _heading(
              context,
              '작전 본부',
              '전국 지하철 방어망',
              p,
              () => Navigator.pop(context),
            ),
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
                                    width: 36,
                                    child: RuinsBanner(
                                      RuinsArt.supply,
                                      height: 27,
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
                                      width: 36,
                                      child: RuinsBanner(
                                        RuinsArt.archive,
                                        height: 26,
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
                            const ColoredBox(color: coal),
                            const Align(
                              alignment: Alignment.centerRight,
                              child: FractionallySizedBox(
                                widthFactor: .68,
                                heightFactor: 1,
                                child: RuinsImage(RuinsArt.command),
                              ),
                            ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xff151918),
                                    Color(0xf5151918),
                                    Color(0x19151918),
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
                      child: Semantics(
                        button: true,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: prepare,
                            borderRadius: BorderRadius.circular(8),
                            child: _panel(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _section(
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
                                            borderRadius: BorderRadius.circular(
                                              9,
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.cover,
                                              alignment: const Alignment(
                                                .42,
                                                -.5,
                                              ),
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
                                                  '목표 역',
                                                  _target(n),
                                                  split: 82,
                                                ),
                                              ),
                                              Expanded(
                                                child: _line(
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
                                        child: _label(
                                          '${_tiers[tier]} 진행도',
                                          15,
                                        ),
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
                      ),
                    ),
                    gap,
                    Row(
                      children: [
                        Expanded(
                          child: _action(
                            '작전 준비',
                            RuinsArt.terminal,
                            prepare,
                            primary: true,
                            size: 21,
                            height: short ? 58 : 70,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _action(
                            '타워 무기고',
                            RuinsArt.arsenal,
                            arsenal,
                            primary: true,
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
                                '작전 본부',
                                '타워 연구',
                                '보급',
                                '대원',
                              ]) ...[
                                if (item != '작전 본부') const SizedBox(width: 4),
                                Expanded(
                                  child: _action(
                                    item,
                                    _subjectArt(item),
                                    item == '작전 본부'
                                        ? null
                                        : item == '타워 연구'
                                        ? arsenal
                                        : () => _info(context, p, item),
                                    size: 13,
                                    height: short ? 54 : 61,
                                  ),
                                ),
                              ],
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
    if (event is! KeyDownEvent ||
        busy ||
        ModalRoute.of(context)?.isCurrent != true) {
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
                                                child: const RuinsImage(
                                                  RuinsArt.terminal,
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
                      null,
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
                      RuinsArt.terminal,
                      busy ? null : enter,
                      primary: true,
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
                        child: _label('STAGE ${_num(n)}', 22, color: coal),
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
        Expanded(flex: 10, child: _line('목표 역', _target(n), split: 117)),
        Expanded(
          flex: 10,
          child: _line(
            '진입 방향',
            _approach(n) + (n % 8 == 1 || n % 8 == 2 ? ' (2개)' : ''),
            split: 117,
          ),
        ),
        Expanded(
          flex: 10,
          child: _line('난이도', _tiers[stageCampaign(n) - 1], split: 117),
        ),
        Expanded(
          flex: 15,
          child: _line(
            '웨이브 예측',
            '보스 ${Battle.bossSpawnTimes.length}회',
            detail: '$times초',
            split: 117,
          ),
        ),
        Expanded(
          flex: 15,
          child: _line(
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
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RuinsImage(won ? RuinsArt.command : RuinsArt.entrance),
                    ColoredBox(
                      color: won
                          ? const Color(0x8a151918)
                          : const Color(0xa13a170a),
                    ),
                    Center(
                      child: _label(
                        won ? '작전 완료' : '방어 실패',
                        42,
                        color: won ? signal : ink,
                      ),
                    ),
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
                          _section('작전 보상'),
                          const SizedBox(height: 4),
                          Expanded(
                            child: _panel(
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  const SizedBox(
                                    width: 51,
                                    child: RuinsBanner(
                                      RuinsArt.supply,
                                      height: 38,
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
                                    color: coal,
                                  ),
                                ),
                                Expanded(child: _label(_place(n), 22)),
                                Expanded(
                                  child: _line(
                                    '목표 역',
                                    _target(n),
                                    split: 85,
                                    font: 14,
                                  ),
                                ),
                                Expanded(
                                  child: _line(
                                    '진입 방향',
                                    _approach(n),
                                    split: 85,
                                    font: 14,
                                  ),
                                ),
                                Expanded(
                                  child: _line(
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
              RuinsArt.terminal,
              () => Navigator.pop(context),
              primary: true,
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
                RuinsArt.archive,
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
              RuinsBanner(_subjectArt(name), height: 100),
              const SizedBox(height: 12),
              if (name == '보급')
                _Supply(p)
              else if (name == '작전 기록') ...[
                if (p.history.isEmpty)
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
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
                    title: Text(
                      '${r.won ? '성공' : '실패'} · ${_num(r.stage)} · ${_place(r.stage)}',
                    ),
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
                    leading: SizedBox(
                      width: 46,
                      height: 36,
                      child: Opacity(
                        opacity: p.stage > goal.$1 || p.complete ? 1 : .45,
                        child: const RuinsBanner(RuinsArt.medal, height: 36),
                      ),
                    ),
                    title: Text(goal.$2),
                    subtitle: Text(
                      '${p.stage > goal.$1 || p.complete ? '달성' : '미달성'} · STAGE ${_num(goal.$1)} 클리어',
                    ),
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
                    leading: _TransparentTowerImage(
                      assetPath: towerAssetPath(e.key),
                      width: 49,
                      height: 42,
                    ),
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
