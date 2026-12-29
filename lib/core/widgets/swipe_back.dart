import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Свайп-назад от левого края экрана (как в Telegram).
///
/// Полоса у левого края перехватывает горизонтальный свайп вправо: после
/// порога вызывается «назад» — pop текущего экрана, а если стека нет,
/// переход на [fallbackLocation]. Работает и при навигации системными
/// кнопками (без системного жеста от края).
class SwipeBack extends StatefulWidget {
  const SwipeBack({
    super.key,
    required this.child,
    this.fallbackLocation = '/chats',
    this.edgeWidth = 22,
    this.distanceThreshold = 56,
    this.velocityThreshold = 480,
  });

  final Widget child;
  final String fallbackLocation;
  final double edgeWidth;
  final double distanceThreshold;
  final double velocityThreshold;

  @override
  State<SwipeBack> createState() => _SwipeBackState();
}

class _SwipeBackState extends State<SwipeBack> {
  double _drag = 0;
  bool _triggered = false;

  void _back() {
    final navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    } else {
      context.go(widget.fallbackLocation);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: widget.edgeWidth,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) {
              _drag = 0;
              _triggered = false;
            },
            onHorizontalDragUpdate: (details) {
              _drag += details.primaryDelta ?? 0;
              if (!_triggered && _drag >= widget.distanceThreshold) {
                _triggered = true;
                _back();
              }
            },
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (!_triggered && velocity >= widget.velocityThreshold) {
                _triggered = true;
                _back();
              }
              _drag = 0;
              _triggered = false;
            },
            onHorizontalDragCancel: () {
              _drag = 0;
              _triggered = false;
            },
          ),
        ),
      ],
    );
  }
}
