import 'dart:math' as math;

import 'package:flutter/material.dart';

const ink = Color(0xff0b1116);
const panel = Color(0xff141e25);
const line = Color(0xff2a3a43);
const signal = Color(0xffd6f46b);
const mist = Color(0xff95a9ad);
const danger = Color(0xffff785e);

ThemeData gameTheme() => ThemeData(
  brightness: Brightness.dark,
  useMaterial3: true,
  scaffoldBackgroundColor: ink,
  colorScheme: const ColorScheme.dark(
    primary: signal,
    onPrimary: ink,
    secondary: Color(0xff73d9c4),
    surface: panel,
    error: danger,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: ink,
    foregroundColor: Colors.white,
    centerTitle: false,
    elevation: 0,
    titleTextStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
  ),
  dividerColor: line,
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 52),
      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      side: const BorderSide(color: line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: ink,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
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
String towerRole(String name) => name == '산탄 포대' ? '동시 3개체 공격' : '단일 대상 공격';

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color = signal});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 10,
      letterSpacing: 2.1,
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
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: accent?.withValues(alpha: .5) ?? line),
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
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 6),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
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
        text: '반월당  →',
        style: TextStyle(
          color: Color(0xffd6f46b),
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
