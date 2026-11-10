import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart' show normalize;

/// Một bài kinh (nguồn conggiao.org, đóng gói sẵn trong app).
class Kinh {
  final String id, title, url, html;
  final String searchKey;

  Kinh.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      title = j['ten'],
      url = j['url'],
      html = j['html'],
      searchKey = normalize(j['ten']);
}

Future<List<Kinh>>? _all;

Future<List<Kinh>> loadKinh() => _all ??= rootBundle
    .loadString('assets/kinh.json')
    .then((raw) => [for (final j in jsonDecode(raw) as List) Kinh.fromJson(j)]);

/// Kinh yêu thích (thả tim), giữ thứ tự người dùng thêm.
class FavoriteKinh extends ChangeNotifier {
  FavoriteKinh._();
  static final instance = FavoriteKinh._();

  final List<String> _ids = [];
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    final p = await SharedPreferences.getInstance();
    _ids.addAll(p.getStringList('fav_kinh') ?? const []);
    _loaded = true;
    notifyListeners();
  }

  bool contains(Kinh k) => _ids.contains(k.id);
  List<String> get ids => List.unmodifiable(_ids);

  Future<void> toggle(Kinh k) async {
    if (!_ids.remove(k.id)) _ids.add(k.id);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('fav_kinh', _ids);
  }
}
