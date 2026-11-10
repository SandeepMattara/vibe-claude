import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'custom_churches.dart';
import 'models.dart';
import 'notifications.dart';

/// Nhà thờ yêu thích + cài đặt nhắc lễ, lưu trên máy (khoá = url nhà thờ).
class MyChurches extends ChangeNotifier {
  MyChurches._();
  static final instance = MyChurches._();

  static const reminderOptions = [0, 15, 30, 60]; // phút trước lễ, 0 = tắt

  final List<String> _favs = [];
  final Map<String, int> _reminders = {};
  bool _loaded = false;

  List<String> get favorites => List.unmodifiable(_favs);
  bool isFavorite(Parish p) => _favs.contains(p.url);
  int reminderOf(Parish p) => _reminders[p.url] ?? 0;

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _favs.addAll(prefs.getStringList('fav') ?? const []);
    final raw = prefs.getString('reminders');
    if (raw != null) {
      _reminders.addAll(Map<String, int>.from(jsonDecode(raw) as Map));
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('fav', _favs);
    await prefs.setString('reminders', jsonEncode(_reminders));
    notifyListeners();
    await Notifications.rescheduleAll();
  }

  Future<void> toggleFavorite(Parish p) async {
    if (!_favs.remove(p.url)) {
      _favs.add(p.url);
    } else {
      _reminders.remove(p.url);
    }
    await _save();
  }

  /// Bật nhắc cũng tự thêm vào yêu thích để dễ quản lý ở "Nhà thờ của tôi".
  Future<void> setReminder(Parish p, int minutes) async {
    if (minutes == 0) {
      _reminders.remove(p.url);
    } else {
      _reminders[p.url] = minutes;
      if (!_favs.contains(p.url)) _favs.add(p.url);
    }
    await _save();
  }

  /// Nhà thờ yêu thích (đúng thứ tự đã thêm) cùng danh sách giáo phận chứa nó.
  Future<List<(Parish, List<Parish>)>> resolve() async {
    await load();
    if (_favs.isEmpty) return const [];
    final byUrl = <String, (Parish, List<Parish>)>{};
    final custom = await CustomChurches.instance.load();
    for (final p in custom) {
      if (_favs.contains(p.url)) byUrl[p.url] = (p, custom);
    }
    for (final d in await loadDioceses()) {
      final list = await loadParishes(d);
      for (final p in list) {
        if (_favs.contains(p.url)) byUrl[p.url] = (p, list);
      }
    }
    return [
      for (final u in _favs)
        if (byUrl[u] != null) byUrl[u]!,
    ];
  }

  Map<String, int> get reminders => Map.unmodifiable(_reminders);
}
