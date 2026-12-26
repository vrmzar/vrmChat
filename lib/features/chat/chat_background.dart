import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/chat/wallpaper.dart';

/// Фон приложения/чата: вертикальный градиент, оранжевое свечение и узор по
/// выбранному пресету (или своё фото из галереи, хранится локально).
class ChatBackground extends ConsumerWidget {
  const ChatBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pref = ref.watch(wallpaperProvider).value ?? const WallpaperPref();

    if (pref.isCustom) {
      return Stack(
        children: [
          Positioned.fill(
            child: Image.file(
              File(pref.customPath!),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  CustomPaint(painter: _ChatBackgroundPainter(dark: dark)),
            ),
          ),
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: dark ? 0.35 : 0.18),
            ),
          ),
          child,
        ],
      );
    }

    return CustomPaint(
      painter: _ChatBackgroundPainter(dark: dark, pattern: pref.presetId),
      child: child,
    );
  }
}

/// Мини-превью фона для экрана выбора обоев.
class WallpaperPreview extends StatelessWidget {
  const WallpaperPreview({super.key, required this.presetId});

  final String presetId;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(painter: _ChatBackgroundPainter(dark: dark, pattern: presetId));
  }
}

class _ChatBackgroundPainter extends CustomPainter {
  _ChatBackgroundPainter({required this.dark, this.pattern = WallpaperPresets.defaultId});

  final bool dark;
  final String pattern;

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

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = orange.withValues(alpha: dark ? 0.24 : 0.22);
    final dot = Paint()..color = orange.withValues(alpha: dark ? 0.30 : 0.28);

    switch (pattern) {
      case 'dots':
        _dotsPattern(canvas, size, dot);
      case 'waves':
        _wavesPattern(canvas, size, stroke);
      case 'grid':
        _gridPattern(canvas, size, stroke);
      case 'rings':
        _ringsPattern(canvas, size, stroke);
      default:
        _doodlesPattern(canvas, size, stroke, dot);
    }
  }

  void _doodlesPattern(Canvas canvas, Size size, Paint stroke, Paint dot) {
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

  void _dotsPattern(Canvas canvas, Size size, Paint dot) {
    for (var y = 20.0; y < size.height; y += 46) {
      final offset = ((y / 46).round().isEven) ? 0.0 : 23.0;
      for (var x = 20.0 + offset; x < size.width; x += 46) {
        canvas.drawCircle(Offset(x, y), 2.4, dot);
      }
    }
  }

  void _wavesPattern(Canvas canvas, Size size, Paint stroke) {
    for (var y = 30.0; y < size.height + 40; y += 70) {
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= size.width; x += 8) {
        path.lineTo(x, y + math.sin((x / 90) + y / 70) * 14);
      }
      canvas.drawPath(path, stroke);
    }
  }

  void _gridPattern(Canvas canvas, Size size, Paint stroke) {
    const step = 64.0;
    for (var y = 24.0; y < size.height; y += step) {
      for (var x = 24.0; x < size.width; x += step) {
        canvas.drawLine(Offset(x - 6, y), Offset(x + 6, y), stroke);
        canvas.drawLine(Offset(x, y - 6), Offset(x, y + 6), stroke);
      }
    }
  }

  void _ringsPattern(Canvas canvas, Size size, Paint stroke) {
    const cell = 140.0;
    final cols = (size.width / cell).ceil() + 2;
    final rows = (size.height / cell).ceil() + 2;
    for (var r = -1; r < rows; r++) {
      for (var c = -1; c < cols; c++) {
        final center = Offset(
          c * cell + (r.isEven ? 0 : cell / 2),
          r * cell,
        );
        canvas.drawCircle(center, 16, stroke);
        canvas.drawCircle(center, 34, stroke..color = stroke.color.withValues(alpha: stroke.color.a * 0.6));
        stroke.color = orange.withValues(alpha: dark ? 0.24 : 0.22);
      }
    }
  }

  void _smileBubble(Canvas canvas, Paint stroke, Paint dot) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-34, -28, 68, 52), const Radius.circular(18)),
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
      RRect.fromRectAndRadius(const Rect.fromLTWH(-34, -28, 68, 52), const Radius.circular(18)),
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
      oldDelegate.dark != dark || oldDelegate.pattern != pattern;
}
