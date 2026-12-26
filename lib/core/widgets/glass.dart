import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Стеклянная панель в духе HyperOS: размытие фона + полупрозрачный градиент +
/// тонкая светлая обводка + мягкая тень.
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
    final fill = opacity ?? (dark ? 0.78 : 0.80);
    final base = dark ? const Color(0xFF1C2129) : Colors.white;
    final shape = radius ?? BorderRadius.circular(borderRadius);

    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: shape,
            border: border ??
                Border.all(
                  color: dark
                      ? Colors.white.withValues(alpha: 0.14)
                      : Colors.white.withValues(alpha: 0.7),
                  width: 1,
                ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                base.withValues(alpha: (fill + 0.08).clamp(0.0, 1.0)),
                base.withValues(alpha: fill),
              ],
            ),
            boxShadow: shadow
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: dark ? 0.38 : 0.12),
                      blurRadius: 26,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: child,
        ),
      ),
    );
  }
}
