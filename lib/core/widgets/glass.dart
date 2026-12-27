import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Матрица насыщенности для ColorFilter (saturate как в CSS backdrop-filter).
List<double> _saturationMatrix(double s) {
  const lumR = 0.213;
  const lumG = 0.715;
  const lumB = 0.072;
  final sr = (1 - s) * lumR;
  final sg = (1 - s) * lumG;
  final sb = (1 - s) * lumB;
  return <double>[
    sr + s, sg, sb, 0, 0,
    sr, sg + s, sb, 0, 0,
    sr, sg, sb + s, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

/// Стекло в духе iOS Liquid Glass / HyperOS: размытие фона с повышенной
/// насыщенностью (чтобы цвет фона «просвечивал» и не серел), лёгкая тонировка,
/// блик по краям и диагональный sheen.
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.borderRadius = 24,
    this.radius,
    this.opacity,
    this.blur = 24,
    this.border,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final BorderRadius? radius;
  final double? opacity;
  final double blur;
  final BoxBorder? border;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shape = radius ?? BorderRadius.circular(borderRadius);
    final fill = opacity ?? (dark ? 0.36 : 0.46);
    final base = dark ? const Color(0xFF0A0F15) : Colors.white;
    final white = Colors.white;

    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.compose(
          outer: ColorFilter.matrix(_saturationMatrix(1.6)),
          inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            border: border ??
                Border.all(
                  color: white.withValues(alpha: dark ? 0.18 : 0.55),
                  width: 1,
                ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                base.withValues(alpha: (fill + 0.05).clamp(0.0, 1.0)),
                base.withValues(alpha: fill),
              ],
            ),
          ),
          child: Stack(
            children: [
              // Sheen: диагональный блик и яркая кромка сверху.
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: shape,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0.0, 0.35, 0.65, 1.0],
                        colors: [
                          white.withValues(alpha: dark ? 0.14 : 0.34),
                          white.withValues(alpha: 0.0),
                          white.withValues(alpha: 0.0),
                          white.withValues(alpha: dark ? 0.05 : 0.10),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(padding: padding, child: child),
            ],
          ),
        ),
      ),
    );
  }
}
