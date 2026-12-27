import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Черновики сообщений по чатам. Хранятся только локально
/// (SharedPreferences), в Firestore ничего не пишем.
class DraftStore {
  DraftStore._();

  static final DraftStore instance = DraftStore._();
  static const String _prefix = 'draft_';

  final Map<String, String> _drafts = {};

  /// Меняется при любом изменении черновиков — для перерисовки списка чатов.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  bool _loaded = false;
  Timer? _flushTimer;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys()) {
        if (!key.startsWith(_prefix)) continue;
        final value = prefs.getString(key);
        if (value != null && value.trim().isNotEmpty) {
          _drafts[key.substring(_prefix.length)] = value;
        }
      }
    } catch (_) {
      // Черновики — необязательная вещь: без хранилища просто работаем без них.
    }
    _loaded = true;
    revision.value++;
  }

  String get(String chatId) => _drafts[chatId] ?? '';

  void set(String chatId, String text) {
    if (text.trim().isEmpty) {
      if (_drafts.remove(chatId) == null) return;
    } else {
      if (_drafts[chatId] == text) return;
      _drafts[chatId] = text;
    }
    revision.value++;
    _flushTimer?.cancel();
    _flushTimer = Timer(const Duration(milliseconds: 400), flush);
  }

  /// Записывает черновики на диск (вызывается с задержкой и при уходе с экрана).
  Future<void> flush() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (!_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stale = prefs
          .getKeys()
          .where((key) =>
              key.startsWith(_prefix) &&
              !_drafts.containsKey(key.substring(_prefix.length)))
          .toList();
      for (final key in stale) {
        await prefs.remove(key);
      }
      for (final entry in _drafts.entries) {
        await prefs.setString('$_prefix${entry.key}', entry.value);
      }
    } catch (_) {}
  }
}
