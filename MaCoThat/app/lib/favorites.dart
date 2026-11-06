import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio.dart';

/// Một mục yêu thích: truyện chữ (theo thư mục) hoặc truyện MP3.
class Favorite {
  Favorite.story(String dir, this.title)
    : type = 'story',
      key = dir,
      audio = null;

  Favorite.audio(AudioStory s)
    : type = 'audio',
      key = '${s.id}',
      title = s.title,
      audio = s;

  Favorite._(this.type, this.key, this.title, this.audio);

  factory Favorite.fromJson(Map j) => Favorite._(
    j['type'],
    j['key'],
    j['title'],
    j['audio'] == null ? null : AudioStory.fromRow(j['audio']),
  );

  final String type, key, title;
  final AudioStory? audio;

  String get id => '$type:$key';

  Map toJson() => {
    'type': type,
    'key': key,
    'title': title,
    if (audio != null) 'audio': audio!.toRow(),
  };
}

/// Danh sách yêu thích, mới thả tim nằm trên.
class Favorites extends ChangeNotifier {
  Favorites._();

  static final instance = Favorites._();
  List<Favorite> _items = [];
  bool _loaded = false;

  List<Favorite> get items => _items;

  Future<void> load() async {
    if (_loaded) return;
    final p = await SharedPreferences.getInstance();
    _items = [
      for (final s in p.getStringList('favs') ?? <String>[])
        Favorite.fromJson(jsonDecode(s)),
    ];
    _loaded = true;
    notifyListeners();
  }

  bool has(String id) => _items.any((f) => f.id == id);

  Future<void> toggle(Favorite f) async {
    await load();
    has(f.id) ? _items.removeWhere((e) => e.id == f.id) : _items.insert(0, f);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('favs', [
      for (final e in _items) jsonEncode(e.toJson()),
    ]);
  }
}
