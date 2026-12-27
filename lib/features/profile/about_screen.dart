import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Экран «Хули?» (ссылка внизу «Профиля»): киношные титры, бегущие снизу
/// вверх на чёрном фоне. Тап — пауза/продолжить, в конце — «Смотреть заново».
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen>
    with SingleTickerProviderStateMixin {
  static const _amber = Color(0xFFFF9F00);
  static const _scrollSpeed = 14.0; // пикселей в секунду

  late final AnimationController _controller;
  final ScrollController _scroll = ScrollController();
  bool _paused = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 50),
    );
    _controller.addListener(_onTick);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _done = true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onTick() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) return;
    _scroll.jumpTo((_controller.value * max).clamp(0.0, max));
  }

  void _start() {
    if (!mounted || !_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) return;
    _controller.duration = Duration(
      milliseconds: (max / _scrollSpeed * 1000).round(),
    );
    _controller.forward(from: 0);
  }

  void _togglePause() {
    if (_done) return;
    if (_controller.isAnimating) {
      _controller.stop();
      setState(() => _paused = true);
    } else {
      _controller.forward();
      setState(() => _paused = false);
    }
  }

  void _restart() {
    setState(() {
      _done = false;
      _paused = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _controller.reset();
    _start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Хули?'),
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final h = constraints.maxHeight;
            final logoSize = (h * 0.30).clamp(140.0, 280.0);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _togglePause,
              child: Stack(
                children: [
                  SingleChildScrollView(
                    controller: _scroll,
                    physics: const NeverScrollableScrollPhysics(),
                    child: Column(
                      children: [
                        SizedBox(height: h * 0.30),
                        _Intro(logoSize: logoSize, amber: _amber),
                        const SizedBox(height: 36),
                        const _Section(
                          title: 'В ГЛАВНЫХ РОЛЯХ',
                          children: [
                            _Credit('Стас', role: 'Старший специалист по скриншотам'),
                            _Credit('Стас', role: 'Специалист по вопросам «а что это такое и что это значит?»'),
                            _Credit('Лира', role: 'Мастер по «посмотри-чё-там-получилось»'),
                            _Credit('Лира', role: 'AI-ассистент, специалист по «щас поправлю»'),
                            _Credit('Лира', role: 'Главный инженер по стеклу и невидимым уголкам'),
                          ],
                        ),
                        const _Section(
                          title: 'СЦЕНАРИЙ',
                          children: [
                            _Credit('Стас', role: 'идея, сюжет, режиссура'),
                            _Credit('Лира', role: 'диалоги с компилятором и сцены «а давай ещё вот так»'),
                          ],
                        ),
                        const _Section(
                          title: 'ПРОДЮСЕРЫ',
                          children: [
                            _Credit('Стас', role: 'принимает решения и говорит «го»'),
                            _Credit('Лира', role: '«ну я попробую»'),
                            _Credit('Gradle-демон', role: 'сборка со второй попытки'),
                          ],
                        ),
                        const _Section(
                          title: 'В РОЛЯХ ВТОРОГО ПЛАНА',
                          children: [
                            _Credit('Xiaomi HyperOS', role: 'круглые маски иконок'),
                            _Credit('Wi‑Fi-отладка', role: 'драматический выход и внезапное исчезновение'),
                            _Credit('uCrop', role: 'кроп фона с «ОК»'),
                            _Credit('FEEDBACK.md', role: 'эпизодическая роль (снят с производства)'),
                          ],
                        ),
                        const _Section(
                          title: 'ХУДОЖНИКИ-ПОСТАНОВЩИКИ',
                          children: [
                            _Credit('Лира', role: 'liquid glass: blur + saturate 1.6 + sheen + rim'),
                            _Credit('Стас', role: '«Вообще огонь!», «Круче», «Супер!»'),
                            _Credit('Gemini', role: 'финальный логотип (пока не кончились токены)'),
                            _Credit('Янтарный #FF9F00', role: 'главный свет'),
                            _Credit('Тёмный #131B22', role: 'главная тьма'),
                          ],
                        ),
                        const _Section(
                          title: 'ДЕКОРАЦИИ И РЕКВИЗИТ',
                          children: [
                            _Credit('ChatBackground', role: '5 пресетов и своё фото'),
                            _Credit('GlassContainer', role: 'стекло'),
                            _Credit('Пузыри', role: 'свои янтарные и чужие серые'),
                            _Credit('Обои с луной', role: 'случайный шестой пресет'),
                          ],
                        ),
                        const _Section(
                          title: 'МОНТАЖ',
                          children: [
                            _Credit('Лира', role: '«щас поправлю»'),
                            _Credit('Стас', role: '«Стой, стой, стой, это наоборот как надо»'),
                          ],
                        ),
                        const _Section(
                          title: 'ПРИ ПОДДЕРЖКЕ',
                          children: [
                            _Credit(
                              'Firebase Spark',
                              role: '50 000 чтений в день · 0 ₽ с карты',
                              note: 'Blaze и Cloud Functions в титрах не участвуют',
                            ),
                          ],
                        ),
                        const _Section(
                          title: 'ПРИ НЕПОСРЕДСТВЕННОМ УЧАСТИИ',
                          children: [
                            _Credit('Коррах', role: 'проверка на Realme 6 Pro'),
                            _Credit('Тот чувак из Google', role: 'зарезал оплату российских карт, и поэтому мы так экономны'),
                            _Credit('Wi‑Fi-отладка', role: 'за то, что всегда возвращается'),
                            _Credit('41 тест', role: 'массовка'),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const _Section(
                          title: 'СПАСИБО ЗА ПРОСМОТР',
                          children: [
                            _Finale(amber: _amber),
                          ],
                        ),
                        SizedBox(height: h * 0.75),
                      ],
                    ),
                  ),
                  if (_paused && !_done)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 28,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Text(
                            'Пауза · коснитесь, чтобы продолжить',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.75),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_done)
                    Positioned.fill(
                      child: Center(
                        child: OutlinedButton.icon(
                          onPressed: _restart,
                          icon: const Icon(Icons.replay),
                          label: const Text('Смотреть заново'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _amber,
                            side: BorderSide(
                              color: _amber.withValues(alpha: 0.6),
                            ),
                            backgroundColor: Colors.black.withValues(alpha: 0.6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.logoSize, required this.amber});

  final double logoSize;
  final Color amber;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Image.asset(
          'assets/branding/logo_glyph.png',
          width: logoSize,
          height: logoSize,
          filterQuality: FilterQuality.high,
        ),
        const SizedBox(height: 8),
        const Text(
          'vrmChat',
          style: TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'кино от vrmChat',
          style: TextStyle(
            color: amber.withValues(alpha: 0.85),
            fontSize: 12,
            letterSpacing: 2.4,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 44),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 3.2,
            ),
          ),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit(this.name, {this.role, this.note});

  final String name;
  final String? role;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
      child: Column(
        children: [
          Text(
            name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
          if (role != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                role!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFFF9F00),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.3,
                ),
              ),
            ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                note!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.45),
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  height: 1.3,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Finale extends StatelessWidget {
  const _Finale({required this.amber});

  final Color amber;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'vrmChat',
          style: TextStyle(
            color: amber,
            fontSize: 30,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 10),
        FutureBuilder<PackageInfo>(
          future: PackageInfo.fromPlatform(),
          builder: (context, snapshot) {
            final info = snapshot.data;
            return Text(
              info == null
                  ? ''
                  : '${info.version} (build ${info.buildNumber.padLeft(4, '0')})',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Text(
          'Сделано на Flutter + Firebase',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'vrmChat — техническое название',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.35),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '© 2026 vrmzar',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.35),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
