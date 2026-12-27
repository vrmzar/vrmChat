import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Экран «О приложении» (открывается по ссылке «Хули?» в профиле):
/// лого на чёрном фоне, версия и авторы.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _amber = Color(0xFFFF9F00);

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
            final logoSize = (constraints.maxHeight * 0.30).clamp(140.0, 300.0);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 40).clamp(0.0, double.infinity),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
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
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FutureBuilder<PackageInfo>(
                      future: PackageInfo.fromPlatform(),
                      builder: (context, snapshot) {
                        final info = snapshot.data;
                        return Text(
                          info == null
                              ? ''
                              : '${info.version} (build ${info.buildNumber.padLeft(4, '0')})',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55),
                            fontSize: 13,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 28),
                    const _AuthorCard(
                      name: 'Стас',
                      handle: '@vrmzar',
                      role: 'Старший специалист по скриншотам',
                      extra: 'идея, дизайн, разработка · github.com/vrmzar',
                    ),
                    const SizedBox(height: 12),
                    const _AuthorCard(
                      name: 'OpenCode AI',
                      handle: 'DeepSeek V4.1 Flash',
                      role: 'AI-ассистент · специалист по «щас поправлю»',
                    ),
                    const SizedBox(height: 32),
                    Text(
                      'Сделано на Flutter + Firebase',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.35),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AuthorCard extends StatelessWidget {
  const _AuthorCard({
    required this.name,
    required this.handle,
    required this.role,
    this.extra,
  });

  final String name;
  final String handle;
  final String role;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF141B22),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  handle,
                  style: const TextStyle(
                    color: AboutScreen._amber,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            role,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 14,
            ),
          ),
          if (extra != null) ...[
            const SizedBox(height: 4),
            Text(
              extra!,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
