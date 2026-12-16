import 'dart:math' as math;

import 'package:flutter/material.dart';

const coal = Color(0xff141816);
const ink = Color(0xfff0eade);
const panel = Color(0xff282c27);
const line = Color(0xff60645a);
const signal = Color(0xfff7c275);
const mist = Color(0xffbfc3b7);
const danger = Color(0xffffad90);

class StageEnvironment {
  const StageEnvironment({
    required this.name,
    required this.location,
    required this.railType,
    required this.description,
    required this.image,
    required this.missions,
  });

  final String name;
  final String location;
  final String railType;
  final String description;
  final String image;
  final List<StageMission> missions;
}

class StageMission {
  const StageMission(this.name, this.objective);

  final String name;
  final String objective;
}

StageEnvironment stageEnvironment(int stage) {
  final section = ((stage - 1) % 40) ~/ 10;
  return switch (section) {
    0 => const StageEnvironment(
      name: '도시 진입선',
      location: '목표역 · 도심 외곽',
      railType: '지상 선로',
      description: '폐허가 된 도심을 가로질러 목표역으로 이어지는 방어 구간.',
      image: 'assets/stages/city_approach.webp',
      missions: [
        StageMission('첫 신호', '목표역으로 이어지는 첫 선로를 확보하세요.'),
        StageMission('도심 진입로', '도심 외곽에서 들어오는 감염체를 막으세요.'),
        StageMission('폐쇄 상가', '상가 앞 교차 구간의 방어 지점을 정하세요.'),
        StageMission('신호기 복구', '끊긴 신호 구간을 지키며 방어선을 넓히세요.'),
        StageMission('교차 선로', '양쪽 유입 경로를 살피고 역을 방어하세요.'),
        StageMission('대피 통로', '대피로로 향하는 선로를 끝까지 지키세요.'),
        StageMission('관제실 외곽', '관제 시설 주변의 연결 역을 방어하세요.'),
        StageMission('무너진 분기점', '붕괴된 분기점에 몰려드는 무리를 저지하세요.'),
        StageMission('목표역 전초', '목표역 직전의 마지막 방어 지점을 확보하세요.'),
        StageMission('목표역 방어전', '도심 구역의 마지막 웨이브를 버티세요.'),
      ],
    ),
    1 => const StageEnvironment(
      name: '폐쇄된 지하 통로',
      location: '중앙 환승구역',
      railType: '지하 터널',
      description: '정전된 환승 통로와 굽은 터널에서 감염체의 기습을 막아내세요.',
      image: 'assets/stages/underground_tunnel.webp',
      missions: [
        StageMission('정전 승강장', '불이 꺼진 승강장에서 방어선을 세우세요.'),
        StageMission('침수 터널', '침수 구간을 따라 들어오는 감염체를 저지하세요.'),
        StageMission('환승 복도', '교차 통로를 지나 목표역으로 향하는 경로를 지키세요.'),
        StageMission('비상 통로', '비상 출구로 이어지는 선로의 유입을 막으세요.'),
        StageMission('신호실 접근', '신호실로 이어지는 터널 입구를 방어하세요.'),
        StageMission('끊긴 전력선', '정전된 구간에서 타워 배치 지점을 확보하세요.'),
        StageMission('중앙 환승부', '여러 방향에서 합류하는 감염체를 막으세요.'),
        StageMission('봉쇄 게이트', '폐쇄 게이트 앞 방어 구역을 사수하세요.'),
        StageMission('마지막 승강장', '터널을 빠져나오는 마지막 유입을 막으세요.'),
        StageMission('터널 수문장', '지하 구역의 마지막 웨이브를 버티세요.'),
      ],
    ),
    2 => const StageEnvironment(
      name: '부서진 고가교',
      location: '도심 상부선',
      railType: '고가 선로',
      description: '끊어진 교각과 고가 선로를 따라 몰려오는 무리를 저지하세요.',
      image: 'assets/stages/elevated_bridge.webp',
      missions: [
        StageMission('고가 진입로', '도심 상부선의 진입 구간을 확보하세요.'),
        StageMission('첫 번째 교각', '교각 아래에서 이어지는 선로를 방어하세요.'),
        StageMission('전력 구간', '전력 시설 주변의 방어 지점을 지키세요.'),
        StageMission('상부 환승로', '고가 환승로로 합류하는 경로를 저지하세요.'),
        StageMission('붕괴 교량', '무너진 교량의 남은 선로를 사수하세요.'),
        StageMission('옥상 연결선', '건물 사이로 이어진 상부 선로를 지키세요.'),
        StageMission('신호탑 접근', '신호탑 앞에 도달하는 감염체를 막으세요.'),
        StageMission('우회 교각', '우회 구간에서 양쪽 유입을 차단하세요.'),
        StageMission('도심 끝선', '고가선의 끝에서 목표역 방어를 준비하세요.'),
        StageMission('고가의 포식자', '상부 구역의 마지막 웨이브를 버티세요.'),
      ],
    ),
    _ => const StageEnvironment(
      name: '마지막 차량기지',
      location: '북부 정비구역',
      railType: '입환 선로',
      description: '갈라지는 정비 선로를 끝까지 지키고 최종 웨이브를 버티세요.',
      image: 'assets/stages/rail_depot.webp',
      missions: [
        StageMission('기지 외곽', '차량기지로 이어지는 입환선을 확보하세요.'),
        StageMission('분기기 확보', '여러 갈래로 나뉘는 선로를 방어하세요.'),
        StageMission('정비창 진입', '정비창 입구로 몰려드는 감염체를 저지하세요.'),
        StageMission('유치선 통로', '차량이 멈춘 유치선 주변을 사수하세요.'),
        StageMission('견인 차량', '고립된 열차 주변의 방어 지점을 지키세요.'),
        StageMission('후면 작업선', '정비창 뒤편 선로의 유입 경로를 막으세요.'),
        StageMission('변전소 접근', '기지 전력 시설로 이어지는 경로를 방어하세요.'),
        StageMission('폐차장', '폐차장 사이의 선로를 따라 방어선을 유지하세요.'),
        StageMission('출고선 방어', '마지막 출고선으로 들어오는 무리를 막으세요.'),
        StageMission('차량기지 군체', '차량기지 구역의 마지막 웨이브를 버티세요.'),
      ],
    ),
  };
}

const _stageRegions = [
  (name: '광주', key: 'gwangju'),
  (name: '대전', key: 'daejeon'),
  (name: '부산광역시', key: 'busan-city'),
  (name: '대구', key: 'daegu'),
  (name: '인천', key: 'incheon'),
  (name: '서울특별시', key: 'seoul-city'),
  (name: '부산권', key: 'busan'),
  (name: '수도권', key: 'capital'),
];

int _regionIndex(int stage) => (stage - 1) % _stageRegions.length;

String stageRegionName(int stage) => _stageRegions[_regionIndex(stage)].name;
String stageMapKey(int stage) => _stageRegions[_regionIndex(stage)].key;

String stageTargetStation(int stage) {
  final campaign = (stage - 1) ~/ 40;
  final mapIndex = _regionIndex(stage);
  const targets = [
    ['화정', '시청', '서면', '반월당', '석남', '동대문역사문화공원', '서면', '종로3가'],
    ['농성', '시청', '동래', '청라언덕', '부평구청', '종로3가', '덕천', '서울역'],
    ['상무', '시청', '연산', '명덕', '인천시청', '서울역', '동래', '공덕'],
    ['상무', '정부청사', '교대', '명덕', '인천시청', '홍대입구', '교대', '신도림'],
  ];
  return targets[campaign][mapIndex];
}

StageMission stageMission(int stage) {
  final environment = stageEnvironment(stage);
  final step = (stage - 1) % 10;
  return environment.missions[step];
}

int stageSector(int stage) => ((stage - 1) % 40) ~/ 10 + 1;
int stageSectorStep(int stage) => (stage - 1) % 10 + 1;
int stageCampaign(int stage) => (stage - 1) ~/ 40 + 1;

class StageBackdrop extends StatelessWidget {
  const StageBackdrop({
    super.key,
    required this.stage,
    this.child,
    this.borderRadius = BorderRadius.zero,
    this.darken = .18,
  });

  final int stage;
  final Widget? child;
  final BorderRadius borderRadius;
  final double darken;

  @override
  Widget build(BuildContext context) {
    final environment = stageEnvironment(stage);
    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            environment.image,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            errorBuilder: (context, error, stackTrace) =>
                const ColoredBox(color: panel),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  coal.withValues(alpha: (darken * .35).clamp(0, .55)),
                  coal.withValues(alpha: (darken * .55).clamp(0, .75)),
                  coal.withValues(alpha: (darken * .7).clamp(0, .85)),
                ],
                stops: const [0, .42, 1],
              ),
            ),
          ),
          if (child != null) child!,
        ],
      ),
    );
  }
}

ThemeData gameTheme() => ThemeData(
  fontFamily: 'Rail UI',
  fontFamilyFallback: const ['Rail UI'],
  brightness: Brightness.dark,
  useMaterial3: true,
  scaffoldBackgroundColor: coal,
  colorScheme: const ColorScheme.dark(
    primary: signal,
    onPrimary: coal,
    secondary: Color(0xffa8c4ae),
    surface: panel,
    onSurface: ink,
    onSurfaceVariant: mist,
    outline: line,
    error: danger,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: coal,
    surfaceTintColor: Colors.transparent,
    foregroundColor: ink,
    centerTitle: false,
    elevation: 0,
    titleTextStyle: TextStyle(
      color: ink,
      fontFamily: 'BlackHanSans',
      fontSize: 20,
    ),
  ),
  dividerColor: line,
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 52),
      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      side: const BorderSide(color: line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: panel,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(4),
      borderSide: const BorderSide(color: line),
    ),
  ),
);

IconData towerIcon(String name) => switch (name) {
  '경비 초소' => Icons.security_rounded,
  '산탄 포대' => Icons.grain_rounded,
  '전자기 교란기' => Icons.bolt_rounded,
  '신호 감시탑' => Icons.radar_rounded,
  '선로 차단기' => Icons.fence_rounded,
  '관통 포대' => Icons.my_location_rounded,
  _ => Icons.flare_rounded,
};

String towerAssetPath(String name) => switch (name) {
  '경비 초소' => 'assets/towers/guard_outpost.png',
  '산탄 포대' => 'assets/towers/shotgun_turret.png',
  '전자기 교란기' => 'assets/towers/em_disruptor.png',
  '신호 감시탑' => 'assets/towers/signal_watchtower.png',
  '선로 차단기' => 'assets/towers/track_barricade.png',
  '관통 포대' => 'assets/towers/piercing_cannon.png',
  _ => 'assets/towers/flare_launcher.png',
};
String zombieAssetPath(String kind) => 'assets/zombies/$kind.png';
String towerRole(String name) {
  final range = switch (name) {
    '경비 초소' || '전자기 교란기' || '조명탄 발사대' => 2,
    '신호 감시탑' || '관통 포대' => 3,
    _ => 1,
  };
  final target = name == '산탄 포대' ? '동시 3개체 공격' : '단일 대상 공격';
  return '사거리 $range역 · $target';
}

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color = signal});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 12,
      letterSpacing: .3,
      fontWeight: FontWeight.w800,
      color: color,
    ),
  );
}

class GamePanel extends StatelessWidget {
  const GamePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.accent,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: panel,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: accent ?? line),
      boxShadow: const [
        BoxShadow(
          color: Color(0x12000000),
          blurRadius: 10,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

class ResourceChip extends StatelessWidget {
  const ResourceChip({
    super.key,
    required this.icon,
    required this.value,
    this.color = signal,
  });
  final IconData icon;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: panel,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 6),
        Text(
          value,
          style: const TextStyle(
            color: ink,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

/// Scalable station architecture, painted locally without remote image assets.
class StationScene extends StatelessWidget {
  const StationScene({super.key, this.height = 280});
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: _StationPainter()),
  );
}

class _StationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 600, size.height / 340);
    final paint = Paint();
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 600, 340),
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff1c343b), Color(0xff0a1218)],
        ).createShader(const Rect.fromLTWH(0, 0, 600, 340)),
    );
    paint.shader = null;
    final tunnel = Path()
      ..moveTo(235, 110)
      ..lineTo(365, 110)
      ..lineTo(382, 242)
      ..lineTo(218, 242)
      ..close();
    canvas.drawPath(tunnel, paint..color = const Color(0xff050c10));
    for (var i = 0; i < 5; i++) {
      final d = i * 24.0;
      final arch = Path()
        ..moveTo(12 + d * 1.8, 325 - d * .8)
        ..lineTo(12 + d * 1.8, 18 + d * .9)
        ..lineTo(588 - d * 1.8, 18 + d * .9)
        ..lineTo(588 - d * 1.8, 325 - d * .8);
      canvas.drawPath(
        arch,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10 - i * 1.4
          ..color = const Color(0xff31464d),
      );
    }
    paint.style = PaintingStyle.fill;
    for (final left in [true, false]) {
      final platform = Path()
        ..moveTo(left ? 0 : 600, 340)
        ..lineTo(left ? 0 : 600, 218)
        ..lineTo(left ? 269 : 331, 194)
        ..lineTo(left ? 220 : 380, 340)
        ..close();
      canvas.drawPath(platform, paint..color = const Color(0xff24353b));
      canvas.drawLine(
        Offset(left ? 225 : 375, 340),
        Offset(left ? 271 : 329, 194),
        paint
          ..color = signal.withValues(alpha: .7)
          ..strokeWidth = 5,
      );
    }
    for (var i = 0; i < 10; i++) {
      final y = 211 + math.pow(i / 9, 1.8).toDouble() * 140;
      final spread = (y - 192) * .37;
      canvas.drawLine(
        Offset(300 - spread, y.toDouble()),
        Offset(300 + spread, y.toDouble()),
        paint
          ..color = const Color(0xff3d5055)
          ..strokeWidth = 4,
      );
    }
    for (final x in [254.0, 346.0]) {
      canvas.drawLine(
        Offset(x, 340),
        Offset(300 + (x - 300) * .15, 195),
        paint
          ..color = mist
          ..strokeWidth = 2,
      );
    }
    for (final x in [98.0, 491.0]) {
      canvas.drawRect(
        Rect.fromLTWH(x, 92, 8, 100),
        paint..color = signal.withValues(alpha: .08),
      );
      canvas.drawRect(
        Rect.fromLTWH(x + 2, 92, 3, 90),
        paint..color = const Color(0xffc6ded0),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(203, 46, 194, 45),
        const Radius.circular(3),
      ),
      paint..color = ink,
    );
    canvas.drawRect(
      const Rect.fromLTWH(203, 87, 194, 4),
      paint..color = signal,
    );
    final title = TextPainter(
      text: const TextSpan(
        text: '목표역  →',
        style: TextStyle(
          color: Color(0xffedbe65),
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    title.paint(canvas, Offset(300 - title.width / 2, 53));
    // A distant silhouette and red emergency lamps anchor the survival theme.
    canvas.drawCircle(
      const Offset(302, 184),
      5,
      paint..color = const Color(0xff688b80),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(296, 189, 12, 21),
        const Radius.circular(4),
      ),
      paint,
    );
    for (final x in [229.0, 371.0]) {
      canvas.drawCircle(
        Offset(x, 151),
        12,
        paint..color = danger.withValues(alpha: .08),
      );
      canvas.drawCircle(Offset(x, 151), 3, paint..color = danger);
    }
    canvas.drawRect(
      const Rect.fromLTWH(0, 240, 600, 100),
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x000b1116), ink],
        ).createShader(const Rect.fromLTWH(0, 240, 600, 100)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StationPainter oldDelegate) => false;
}
