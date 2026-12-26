import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/chat/wallpaper.dart';
import '../chat/chat_background.dart';

/// Выбор фона чата: предустановленные узоры и «своё фото» (галерея → кроп).
/// Всё хранится локально на устройстве.
class WallpaperScreen extends ConsumerWidget {
  const WallpaperScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final pref = ref.watch(wallpaperProvider).value ?? const WallpaperPref();

    return Scaffold(
      appBar: AppBar(title: const Text('Фон чата')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('Предустановленные', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.82,
            children: [
              for (final preset in WallpaperPresets.items)
                _PresetTile(
                  presetId: preset.id,
                  title: preset.title,
                  selected: pref.presetId == preset.id,
                  onTap: () => ref
                      .read(wallpaperProvider.notifier)
                      .setPreset(preset.id),
                ),
              _CustomTile(
                selected: pref.presetId == WallpaperPresets.customId,
                customPath: pref.isCustom ? pref.customPath : null,
                onTap: () => _pickCustom(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Фон хранится только на этом устройстве и не синхронизируется с другими. '
            'Собеседник видит свой фон.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCustom(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2160,
        maxHeight: 3840,
        imageQuality: 95,
      );
      if (picked == null) return;

      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        aspectRatio: const CropAspectRatio(ratioX: 9, ratioY: 16),
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 90,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Обрезка фона',
            toolbarColor: const Color(0xFF131B22),
            toolbarWidgetColor: Colors.white,
            statusBarColor: const Color(0xFF131B22),
            activeControlsWidgetColor: const Color(0xFFFF9F00),
            cropFrameColor: const Color(0xFFFF9F00),
            cropGridColor: Colors.white24,
            lockAspectRatio: true,
            hideBottomControls: false,
            initAspectRatio: CropAspectRatioPreset.ratio16x9,
          ),
          IOSUiSettings(title: 'Фон чата'),
        ],
      );
      if (cropped == null) return;

      final dir = await getApplicationDocumentsDirectory();
      final temp = File('${dir.path}/chat_wallpaper_new.jpg');
      await File(cropped.path).copy(temp.path);
      if (!context.mounted) return;

      // Явное подтверждение: превью и кнопки «Отмена» / «ОК».
      final apply = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Применить фон?'),
          content: SizedBox(
            width: 220,
            child: AspectRatio(
              aspectRatio: 9 / 16,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.file(temp, fit: BoxFit.cover),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('ОК'),
            ),
          ],
        ),
      );

      if (apply != true) {
        if (temp.existsSync()) await temp.delete();
        return;
      }

      final stamp = DateTime.now().millisecondsSinceEpoch;
      final target = File('${dir.path}/chat_wallpaper_$stamp.jpg');
      await temp.rename(target.path);
      final oldPath = ref.read(wallpaperProvider).value?.customPath;
      await ref.read(wallpaperProvider.notifier).setCustom(target.path);
      if (oldPath != null && oldPath != target.path) {
        final old = File(oldPath);
        if (old.existsSync()) await old.delete();
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Фон чата применён')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Не удалось установить фото. Попробуйте ещё раз.')),
      );
    }
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.presetId,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String presetId;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? accent : Colors.transparent,
                  width: 3,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: SizedBox.expand(
                child: WallpaperPreview(presetId: presetId),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (selected) ...[
                Icon(Icons.check_circle, size: 16, color: accent),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? accent : null,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CustomTile extends StatelessWidget {
  const _CustomTile({
    required this.selected,
    required this.customPath,
    required this.onTap,
  });

  final bool selected;
  final String? customPath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final colors = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? accent : colors.outlineVariant,
                  width: selected ? 3 : 1,
                ),
                color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: customPath == null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined,
                            size: 36, color: colors.onSurfaceVariant),
                        const SizedBox(height: 6),
                        Text(
                          'Из галереи',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  : Image.file(
                      File(customPath!),
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        Icons.broken_image_outlined,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (selected) ...[
                Icon(Icons.check_circle, size: 16, color: accent),
                const SizedBox(width: 4),
              ],
              Text(
                'Своё фото',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? accent : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
