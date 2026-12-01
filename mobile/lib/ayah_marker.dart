import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The ayah-end marker (۝) from the Mushaf, drawn as an eight-point star around a circle with the number
/// inside. Used for each lesson on the path: filled when done, outlined in gold for today, faint ahead.
enum MarkerState { done, today, ahead }

class AyahMarker extends StatelessWidget {
  const AyahMarker({super.key, required this.number, required this.state, this.size = 56, this.arabicDigits = true});
  final int number;
  final MarkerState state;
  final double size;
  final bool arabicDigits;

  static String digits(int n) {
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return '$n'.split('').map((c) => ar[int.parse(c)]).join();
  }

  @override
  Widget build(BuildContext context) {
    final text = arabicDigits ? digits(number) : '$number';
    final color = switch (state) {
      MarkerState.done => Colors.white,
      MarkerState.today => const Color(0xFF0E3F70),
      MarkerState.ahead => SioColors.dark ? const Color(0xFF6E8399) : const Color(0xFF9DB2C8),
    };
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MarkerPainter(state),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: arabicDigits ? 'AmiriQuran' : null,
              fontSize: size * (arabicDigits ? 0.34 : 0.3),
              height: arabicDigits ? 1.15 : 1.0,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  _MarkerPainter(this.state);
  final MarkerState state;

  static const deep = Color(0xFF0E3F70);
  static const sio = Color(0xFF1A62A8);
  static const gold = Color(0xFFC9A24B);

  Path _star(Offset c, double r) {
    // two squares turned 45° to each other, merged into one eight-point star outline
    final p = Path();
    for (var k = 0; k < 16; k++) {
      final a = -pi / 2 + k * pi / 8;
      final rr = k.isEven ? r : r * 0.86;
      final q = c + Offset(cos(a) * rr, sin(a) * rr);
      k == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2 * 0.96;
    final star = _star(c, r);
    final inner = r * 0.66;
    switch (state) {
      case MarkerState.done:
        canvas.drawPath(star, Paint()..color = deep);
        canvas.drawCircle(c, inner, Paint()..color = sio);
        canvas.drawCircle(c, inner, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.55));
        // the little dots between the points, like the printed marker
        for (var k = 0; k < 8; k++) {
          final a = -pi / 2 + pi / 8 + k * pi / 4;
          canvas.drawCircle(c + Offset(cos(a) * r * 0.78, sin(a) * r * 0.78), r * 0.035, Paint()..color = Colors.white.withValues(alpha: 0.6));
        }
      case MarkerState.today:
        canvas.drawCircle(c, r * 1.05, Paint()
          ..color = gold.withValues(alpha: 0.28)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.25));
        canvas.drawPath(star, Paint()..color = Colors.white);
        canvas.drawPath(star, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = gold);
        canvas.drawCircle(c, inner, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = gold);
      case MarkerState.ahead:
        canvas.drawPath(star, Paint()..color = SioColors.surface);
        canvas.drawPath(star, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = SioColors.dark ? const Color(0xFF3A4A5C) : const Color(0xFFC9D6E4));
        canvas.drawCircle(c, inner, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = SioColors.dark ? const Color(0xFF2C3844) : const Color(0xFFDCE5EF));
    }
  }

  @override
  bool shouldRepaint(_MarkerPainter o) => o.state != state;
}
