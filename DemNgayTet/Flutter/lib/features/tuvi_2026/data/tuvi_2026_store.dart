import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/tuvi_2026_composer.dart';

/// Chữ tĩnh của trang (sinh bởi `crawler/tuvi_2026_extract.py`).
class TuVi2026Content {
  const TuVi2026Content({
    required this.eyebrow,
    required this.title,
    required this.seal,
    required this.description,
    required this.formNote,
    required this.aboutTitle,
    required this.aboutParagraphs,
    required this.disclaimer,
    required this.predictions,
  });

  final String eyebrow;
  final String title;
  final String seal;
  final String description;
  final String formNote;
  final String aboutTitle;
  final List<String> aboutParagraphs;
  final String disclaimer;

  /// `predictions.json` đã decode — đầu vào của [composeTuVi2026].
  final Map<String, dynamic> predictions;

  static const assetDir = 'assets/tuvi_2026';
  static TuVi2026Content? _cache;

  static Future<TuVi2026Content> load() async {
    if (_cache != null) return _cache!;
    final page = jsonDecode(await rootBundle.loadString('$assetDir/tuvi_2026.json')) as Map<String, dynamic>;
    final predictions =
        jsonDecode(await rootBundle.loadString('$assetDir/predictions.json')) as Map<String, dynamic>;
    final about = page['about'] as Map<String, dynamic>;
    return _cache = TuVi2026Content(
      eyebrow: page['eyebrow'] as String,
      title: page['title'] as String,
      seal: page['seal'] as String,
      description: page['description'] as String,
      formNote: page['formNote'] as String,
      aboutTitle: about['title'] as String,
      aboutParagraphs: (about['paragraphs'] as List).cast<String>(),
      disclaimer: (predictions['meta'] as Map<String, dynamic>)['disclaimer'] as String,
      predictions: predictions,
    );
  }
}

/// Lần xem gần nhất — web lưu ở localStorage `locdaunam_last_tuvi_reading`
/// với cùng các trường {name, year, gender, result, timestamp}.
class TuViSavedReading {
  const TuViSavedReading({required this.name, required this.year, required this.gender, required this.result});

  final String name;
  final int year;
  final String gender;
  final TuViReading result;

  static const _key = 'tuvi_2026.last_reading';

  static Future<TuViSavedReading?> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final name = j['name'];
      final result = j['result'];
      if (name is! String || name.isEmpty || result is! Map<String, dynamic>) return null;
      return TuViSavedReading(
        name: name,
        year: (j['year'] as num).toInt(),
        gender: j['gender'] as String? ?? 'male',
        result: TuViReading.fromJson(result),
      );
    } catch (_) {
      return null; // dữ liệu cũ hỏng thì coi như chưa có
    }
  }

  Future<void> save() async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        _key,
        jsonEncode({
          'name': name,
          'year': year,
          'gender': gender,
          'result': result.toJson(),
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        }),
      );
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } catch (_) {}
  }
}
