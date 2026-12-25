import 'package:flutter/material.dart';

const _pairs = [
  [Color(0xFFFF5A5F), Color(0xFF8E0E2B)],
  [Color(0xFF4FA8FF), Color(0xFF12306E)],
  [Color(0xFFFFC857), Color(0xFF9A5200)],
  [Color(0xFF2EE59D), Color(0xFF05603F)],
  [Color(0xFF9B7BFF), Color(0xFF33207A)],
  [Color(0xFF22D3EE), Color(0xFF0B4F66)],
  [Color(0xFFFF7AC6), Color(0xFF7A1254)],
  [Color(0xFFFF8A3D), Color(0xFF7C2206)],
];

/// Initials of a name: two words give two letters, one word its first three.
String initials(String name) {
  final words = name.split(RegExp(r'[\s\-.]+')).where((w) => w.length > 1).toList();
  if (words.isEmpty) return name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
  if (words.length == 1) return words.first.substring(0, words.first.length.clamp(1, 3)).toUpperCase();
  return (words[0][0] + words[1][0]).toUpperCase();
}

List<Color> colorsFor(String name) => _pairs[name.codeUnits.fold(7, (h, c) => (h * 31 + c) & 0xFFFFFF) % _pairs.length];

/// A shield drawn from the team name. Not a club logo.
class Crest extends StatelessWidget {
  const Crest(this.name, {super.key, this.size = 52});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size * 1.12,
          child: CustomPaint(
            painter: _Shield(colorsFor(name)),
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: size * 0.08),
                child: Text(initials(name),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: size * 0.28,
                        letterSpacing: -0.3)),
              ),
            ),
          ),
        ),
      );
}

class _Shield extends CustomPainter {
  _Shield(this.colors);
  final List<Color> colors;

  Path _path(Size s) => Path()
    ..moveTo(s.width * 0.5, 0)
    ..lineTo(s.width * 0.96, s.height * 0.14)
    ..lineTo(s.width * 0.93, s.height * 0.58)
    ..quadraticBezierTo(s.width * 0.84, s.height * 0.86, s.width * 0.5, s.height)
    ..quadraticBezierTo(s.width * 0.16, s.height * 0.86, s.width * 0.07, s.height * 0.58)
    ..lineTo(s.width * 0.04, s.height * 0.14)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final path = _path(size);
    final rect = Offset.zero & size;
    canvas.drawPath(
        path,
        Paint()
          ..color = colors[0].withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)
              .createShader(rect));
    // A diagonal sheen across the upper half.
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(size.width, 0)
          ..lineTo(0, size.height * 0.62)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: 0.14));
    canvas.restore();
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: 0.45));
  }

  @override
  bool shouldRepaint(_Shield old) => old.colors != colors;
}

/// A round gradient badge for a player.
class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.size = 42});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colorsFor(name)),
            border: Border.all(color: const Color(0x55FFFFFF)),
          ),
          child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
              textScaler: TextScaler.noScaling,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.42)),
        ),
      );
}
