import 'package:flutter/material.dart';

/// The colourful background behind every screen: a gradient, soft circles and
/// faint letters from the app's main languages.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF062B33), Color(0xFF1B1642), Color(0xFF3A1236)]
              : const [Color(0xFFB8F2E6), Color(0xFFD6DEFF), Color(0xFFFFD6E0)],
        ),
      ),
      child: CustomPaint(painter: _Decoration(dark), child: child),
    );
  }
}

class _Decoration extends CustomPainter {
  _Decoration(this.dark);

  final bool dark;

  // Positions are fractions of the screen, so they suit phones and desktops.
  static const _circles = [
    (0.92, 0.08, 0.34, Color(0xFFFFB703)),
    (0.04, 0.42, 0.28, Color(0xFF00B4A6)),
    (0.80, 0.90, 0.40, Color(0xFF7B5CFF)),
  ];
  static const _letters = [
    ('අ', 0.08, 0.80, 0.22),
    ('A', 0.82, 0.62, 0.20),
    ('அ', 0.44, 0.92, 0.18),
    ('あ', 0.90, 0.30, 0.13),
    ('क', 0.14, 0.18, 0.11),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide;
    for (final (x, y, r, color) in _circles) {
      final center = Offset(size.width * x, size.height * y);
      final rect = Rect.fromCircle(center: center, radius: unit * r);
      canvas.drawCircle(
        center,
        unit * r,
        Paint()
          ..shader = RadialGradient(colors: [
            color.withValues(alpha: dark ? 0.35 : 0.45),
            color.withValues(alpha: 0),
          ]).createShader(rect),
      );
    }
    for (final (letter, x, y, scale) in _letters) {
      final painter = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: letter,
          style: TextStyle(
            fontSize: unit * scale,
            fontWeight: FontWeight.bold,
            color: (dark ? Colors.white : const Color(0xFF1B1642))
                .withValues(alpha: 0.07),
          ),
        ),
      )..layout();
      painter.paint(
        canvas,
        Offset(size.width * x, size.height * y) -
            Offset(painter.width / 2, painter.height / 2),
      );
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(_Decoration old) => old.dark != dark;
}
