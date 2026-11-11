import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Dữ liệu trang Tiễn Táo, sinh bởi `crawler/tien_tao_extract.py`
/// (cá chép: module 72064 của chunk `0x10idr00nxnp.js`; bài viết: tien-tao.html).
class Carp {
  const Carp({required this.id, required this.label, required this.image});

  final String id;
  final String label;

  /// Đường dẫn asset đầy đủ.
  final String image;
}

class TienTaoArticle {
  const TienTaoArticle({required this.title, required this.subtitle, required this.paragraphs});

  final String title;
  final String subtitle;

  /// Đoạn văn, chữ đậm đánh dấu bằng `**…**`.
  final List<String> paragraphs;
}

class TienTaoData {
  const TienTaoData({required this.carps, required this.article});

  final List<Carp> carps;
  final TienTaoArticle article;

  static const assetDir = 'assets/tien_tao';
  static TienTaoData? _cache;

  static Future<TienTaoData> load() async {
    if (_cache != null) return _cache!;
    final json = jsonDecode(await rootBundle.loadString('$assetDir/tien_tao.json')) as Map<String, dynamic>;
    final article = json['article'] as Map<String, dynamic>;
    return _cache = TienTaoData(
      carps: [
        for (final c in (json['carps'] as List).cast<Map<String, dynamic>>())
          Carp(id: c['id'] as String, label: c['label'] as String, image: '$assetDir/${c['image']}'),
      ],
      article: TienTaoArticle(
        title: article['title'] as String,
        subtitle: article['subtitle'] as String,
        paragraphs: (article['paragraphs'] as List).cast<String>(),
      ),
    );
  }
}
