import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Một thẻ trò chơi ở trang /tro-choi-dan-gian.
class GameCardData {
  const GameCardData({
    required this.number,
    required this.image,
    required this.tag,
    required this.title,
    required this.description,
    required this.href,
    required this.cta,
  });

  factory GameCardData.fromJson(Map<String, dynamic> j) => GameCardData(
        number: j['number'] as String? ?? '',
        image: j['image'] as String? ?? '',
        tag: j['tag'] as String? ?? '',
        title: j['title'] as String? ?? '',
        description: j['description'] as String? ?? '',
        href: j['href'] as String? ?? '',
        cta: j['cta'] as String? ?? '',
      );

  final String number;

  /// Đường dẫn ảnh trên web (`/menu-tro-choi-bau-cua.webp`, `/caro-board.svg`).
  final String image;
  final String tag;
  final String title;
  final String description;

  /// Trùng với tên route trong `AppRoutes`.
  final String href;
  final String cta;
}

/// Phần chữ đầu trang của một trang trò chơi.
class GamePageText {
  const GamePageText({
    this.eyebrow = '',
    this.title = '',
    this.intro = '',
    this.metaDescription = '',
    this.disclaimer = '',
  });

  factory GamePageText.fromJson(Map<String, dynamic>? j) => GamePageText(
        eyebrow: j?['eyebrow'] as String? ?? '',
        title: j?['title'] as String? ?? '',
        intro: j?['intro'] as String? ?? '',
        metaDescription: j?['metaDescription'] as String? ?? '',
        disclaimer: j?['disclaimer'] as String? ?? '',
      );

  final String eyebrow;
  final String title;
  final String intro;
  final String metaDescription;

  /// Lời nhắc riêng của trang (bầu cua: "…dùng điểm ảo, không đổi thưởng…").
  final String disclaimer;
}

/// Nội dung trích từ web (`assets/games/games.json`, dựng bởi `crawler/games_extract.py`).
class GamesContent {
  const GamesContent({
    required this.index,
    required this.cards,
    required this.disclaimer,
    required this.caro,
    required this.bauCua,
  });

  final GamePageText index;
  final List<GameCardData> cards;

  /// "Xu lộc chỉ dùng trong trò chơi, không mua bán hay quy đổi thành tiền."
  final String disclaimer;
  final GamePageText caro;
  final GamePageText bauCua;

  static Future<GamesContent>? _cache;

  /// Đọc một lần, các màn dùng chung.
  static Future<GamesContent> load() => _cache ??= _read();

  static Future<GamesContent> _read() async {
    final j = jsonDecode(await rootBundle.loadString('assets/games/games.json'))
        as Map<String, dynamic>;
    final index = j['index'] as Map<String, dynamic>? ?? const {};
    return GamesContent(
      index: GamePageText.fromJson(index),
      cards: [
        for (final c in index['cards'] as List? ?? const [])
          GameCardData.fromJson(c as Map<String, dynamic>),
      ],
      disclaimer: index['disclaimer'] as String? ?? '',
      caro: GamePageText.fromJson(j['caro'] as Map<String, dynamic>?),
      bauCua: GamePageText.fromJson(j['bauCua'] as Map<String, dynamic>?),
    );
  }
}
