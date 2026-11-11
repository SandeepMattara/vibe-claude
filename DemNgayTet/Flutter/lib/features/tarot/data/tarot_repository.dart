import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tarot_models.dart';

/// Nạp bộ bài/bài viết/câu mẫu từ asset và lưu lịch sử trải bài cục bộ.
class TarotRepository {
  TarotRepository._(this.deck, this.article, this.parts);

  final List<TarotCard> deck;
  final TarotArticle article;
  final Map<String, dynamic> parts;

  /// Web lưu lần gần nhất ở `locdaunam_last_tarot_reading`; app thêm lịch sử.
  static const _lastKey = 'tarot.last_reading';
  static const _historyKey = 'tarot.history';
  static const historyLimit = 20;

  static Future<TarotRepository> load() async {
    final deckJson = jsonDecode(await rootBundle.loadString('assets/tarot/deck.json')) as Map;
    final pageJson = jsonDecode(await rootBundle.loadString('assets/tarot/page.json')) as Map;
    final parts = jsonDecode(await rootBundle.loadString('assets/tarot/reading_parts.json')) as Map;
    return TarotRepository._(
      (deckJson['cards'] as List).map((e) => TarotCard.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      TarotArticle.fromJson(Map<String, dynamic>.from(pageJson)),
      Map<String, dynamic>.from(parts),
    );
  }

  Future<TarotReading?> loadLast() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_lastKey);
      final r = raw == null ? null : TarotReading.tryParse(jsonDecode(raw));
      // Web chỉ khôi phục khi đã có luận giải.
      return r != null && r.hasResult ? r : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearLast() async {
    try {
      (await SharedPreferences.getInstance()).remove(_lastKey);
    } catch (_) {}
  }

  Future<List<TarotReading>> loadHistory() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_historyKey);
      if (raw == null) return [];
      return (jsonDecode(raw) as List).map(TarotReading.tryParse).whereType<TarotReading>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(TarotReading r) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_lastKey, jsonEncode(r.toJson()));
      final list = [r, ...await loadHistory()].take(historyLimit).map((e) => e.toJson()).toList();
      await p.setString(_historyKey, jsonEncode(list));
    } catch (_) {}
  }

  Future<void> clearHistory() async {
    try {
      (await SharedPreferences.getInstance()).remove(_historyKey);
    } catch (_) {}
  }
}
