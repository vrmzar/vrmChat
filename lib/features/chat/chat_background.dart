import 'package:material_ui/material_ui.dart';

/// Базовый фон чата: вертикальный градиент, мягкое оранжевое свечение и
/// неяркий замощённый узор в оранжевой гамме логотипа (пузырьки со смайлом и
/// «V», точки, крестики, кольца). Рисуется кодом, без картинок.
class ChatBackground extends StatelessWidget {
  const ChatBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: _ChatBackgroundPainter(dark: dark)),
          ),
        ),
        child,
      ],
    );
  }
}

class _ChatBackgroundPainter extends CustomPainter {
  _ChatBackgroundPainter({required this.dark});

  final bool dark;

  static const Color orange = Color(0xFFFF9F00);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Основа: вертикальный градиент.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF1A2430), Color(0xFF0D1218)]
              : const [Color(0xFFFFF9F1), Color(0xFFF6E9DA)],
        ).createShader(rect),
    );

    // 2. Оранжевое свечение в правом верхнем углу.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.75, -0.85),
          radius: 1.0,
          colors: [
            orange.withValues(alpha: dark ? 0.28 : 0.24),
            orange.withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );

    // 3. Узор.
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = orange.withValues(alpha: dark ? 0.24 : 0.22);
    final dot = Paint()..color = orange.withValues(alpha: dark ? 0.30 : 0.28);

    const cell = 150.0;
    final cols = (size.width / cell).ceil() + 2;
    final rows = (size.height / (cell * 0.86)).ceil() + 2;

    for (var r = -1; r < rows; r++) {
      for (var c = -1; c < cols; c++) {
        final dx = c * cell + (r.isEven ? 0 : cell / 2);
        final dy = r * cell * 0.86;
        canvas.save();
        canvas.translate(dx, dy);
        canvas.rotate(((r + c) % 2 == 0 ? -1 : 1) * 0.16);
        switch ((r * 3 + c) % 5) {
          case 0:
            _smileBubble(canvas, stroke, dot);
          case 1:
            _vBubble(canvas, stroke);
          case 2:
            _dots(canvas, dot);
          case 3:
            _cross(canvas, stroke);
          default:
            _ring(canvas, stroke, dot);
        }
        canvas.restore();
      }
    }
  }

  void _smileBubble(Canvas canvas, Paint stroke, Paint dot) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-34, -28, 68, 52),
        const Radius.circular(18),
      ),
      stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-18, 24)
        ..lineTo(-24, 38)
        ..lineTo(-4, 24),
      stroke,
    );
    canvas.drawCircle(const Offset(-11, -8), 3.2, dot);
    canvas.drawCircle(const Offset(11, -8), 3.2, dot);
    canvas.drawPath(
      Path()
        ..moveTo(-12, 4)
        ..quadraticBezierTo(0, 15, 12, 4),
      stroke,
    );
  }

  void _vBubble(Canvas canvas, Paint stroke) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-34, -28, 68, 52),
        const Radius.circular(18),
      ),
      stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(20, 24)
        ..lineTo(28, 38)
        ..lineTo(6, 24),
      stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-12, -12)
        ..lineTo(0, 8)
        ..lineTo(12, -12),
      stroke,
    );
  }

  void _dots(Canvas canvas, Paint dot) {
    canvas.drawCircle(const Offset(-16, -6), 3.2, dot);
    canvas.drawCircle(const Offset(0, 8), 3.2, dot);
    canvas.drawCircle(const Offset(16, -6), 3.2, dot);
    canvas.drawCircle(
      Offset.zero,
      44,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = dot.color.withValues(alpha: dot.color.a * 0.45),
    );
  }

  void _cross(Canvas canvas, Paint stroke) {
    canvas.drawLine(const Offset(-10, -10), const Offset(10, 10), stroke);
    canvas.drawLine(const Offset(10, -10), const Offset(-10, 10), stroke);
  }

  void _ring(Canvas canvas, Paint stroke, Paint dot) {
    canvas.drawCircle(Offset.zero, 15, stroke);
    canvas.drawCircle(const Offset(6, -6), 3.5, dot);
  }

  @override
  bool shouldRepaint(covariant _ChatBackgroundPainter oldDelegate) =>
      oldDelegate.dark != dark;
}
