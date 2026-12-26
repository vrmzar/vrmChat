import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Предустановленные фоны чата и «своё фото».
class WallpaperPresets {
  WallpaperPresets._();

  static const String defaultId = 'default';
  static const String customId = 'custom';

  static const List<({String id, String title})> items = [
    (id: defaultId, title: 'Тёплый узор'),
    (id: 'dots', title: 'Точки'),
    (id: 'waves', title: 'Волны'),
    (id: 'grid', title: 'Сетка'),
    (id: 'rings', title: 'Кольца'),
  ];
}

/// Выбранный фон: id пресета или путь к своему фото.
class WallpaperPref {
  const WallpaperPref({
    this.presetId = WallpaperPresets.defaultId,
    this.customPath,
  });

  final String presetId;
  final String? customPath;

  bool get isCustom =>
      presetId == WallpaperPresets.customId &&
      customPath != null &&
      File(customPath!).existsSync();
}

/// Хранит выбор фона локально (SharedPreferences), файл своего фото — в папке приложения.
class WallpaperController extends AsyncNotifier<WallpaperPref> {
  static const _kPreset = 'wallpaper_preset';
  static const _kCustom = 'wallpaper_custom_path';

  @override
  Future<WallpaperPref> build() async {
    final prefs = await SharedPreferences.getInstance();
    return WallpaperPref(
      presetId: prefs.getString(_kPreset) ?? WallpaperPresets.defaultId,
      customPath: prefs.getString(_kCustom),
    );
  }

  Future<void> setPreset(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPreset, id);
    state = AsyncData(
      WallpaperPref(presetId: id, customPath: state.value?.customPath),
    );
  }

  Future<void> setCustom(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPreset, WallpaperPresets.customId);
    await prefs.setString(_kCustom, path);
    state = AsyncData(
      WallpaperPref(presetId: WallpaperPresets.customId, customPath: path),
    );
  }
}

final wallpaperProvider =
    AsyncNotifierProvider<WallpaperController, WallpaperPref>(
  WallpaperController.new,
);
