import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Надпись с бегущими точками: «Генерируем секретный секрет.» → «..» → «...»
/// Используется вместо крутилки на время вывода ключа из фразы (PBKDF2).
class AnimatedDotsText extends StatefulWidget {
  const AnimatedDotsText(
    this.text, {
    super.key,
    this.style,
    this.interval = const Duration(milliseconds: 350),
  });

  final String text;
  final TextStyle? style;
  final Duration interval;

  @override
  State<AnimatedDotsText> createState() => _AnimatedDotsTextState();
}

class _AnimatedDotsTextState extends State<AnimatedDotsText> {
  Timer? _timer;
  int _dots = 1;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (mounted) setState(() => _dots = _dots % 3 + 1);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      '${widget.text}${'.' * _dots}',
      style: widget.style,
      textAlign: TextAlign.center,
    );
  }
}
