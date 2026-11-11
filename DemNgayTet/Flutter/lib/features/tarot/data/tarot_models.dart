// Model của tính năng Tarot — thuần Dart, không import Flutter.
//
// Hình dạng dữ liệu bám theo API `GET {worker}/cards` (xem crawler/tarot_fetch_deck.py)
// và object `card` mà chunk web `1n99zqto35vyj.js` dựng trước khi gọi `/ai/tarot`.

/// Một lá bài trong bộ 78 lá.
class TarotCard {
  const TarotCard({
    required this.id,
    required this.name,
    required this.type,
    required this.meaningUp,
    required this.meaningRev,
    this.suit,
    this.value,
    this.valueInt,
    this.desc,
    this.imageUrl,
    this.asset,
  });

  /// `name_short` của API, ví dụ `ar00`, `cu02`.
  final String id;
  final String name;

  /// `major` | `minor`.
  final String type;
  final String? suit;
  final String? value;
  final int? valueInt;
  final String meaningUp;
  final String meaningRev;
  final String? desc;
  final String? imageUrl;

  /// Tên file ảnh trong `assets/tarot/` (null nếu lá bài chưa có trong bản crawl).
  final String? asset;

  bool get isMajor => type == 'major';

  /// Web: `"major"===e.type?"Major":"Minor"`.
  String get arcana => isMajor ? 'Major' : 'Minor';

  /// Web: `e.suit.charAt(0).toUpperCase()+e.suit.slice(1)`.
  String? get suitLabel {
    final s = suit;
    if (s == null || s.isEmpty) return null;
    return s[0].toUpperCase() + s.substring(1);
  }

  /// Web: `e.value_int?.toString()||e.value`.
  String? get number => valueInt?.toString() ?? value;

  String? get assetPath => asset == null ? null : 'assets/tarot/$asset';

  /// Đọc từ deck.json (có `id` + `image`) hoặc từ API (có `name_short`).
  factory TarotCard.fromJson(Map<String, dynamic> j) {
    final vi = j['value_int'];
    return TarotCard(
      id: (j['id'] is String ? j['id'] : j['name_short']) as String,
      name: j['name'] as String,
      type: j['type'] as String? ?? 'minor',
      suit: j['suit'] as String?,
      value: j['value']?.toString(),
      valueInt: vi is num ? vi.toInt() : null,
      meaningUp: j['meaning_up'] as String? ?? '',
      meaningRev: j['meaning_rev'] as String? ?? '',
      desc: j['desc'] as String?,
      imageUrl: j['image_url'] as String?,
      asset: j['image'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'suit': suit,
        'value': value,
        'value_int': valueInt,
        'meaning_up': meaningUp,
        'meaning_rev': meaningRev,
        'desc': desc,
        'image_url': imageUrl,
        'image': asset,
      };

  TarotCard withAsset(String? file) => TarotCard(
        id: id,
        name: name,
        type: type,
        suit: suit,
        value: value,
        valueInt: valueInt,
        meaningUp: meaningUp,
        meaningRev: meaningRev,
        desc: desc,
        imageUrl: imageUrl,
        asset: file,
      );
}

/// Lá bài đã rút: kèm chiều xuôi/ngược và vị trí trong trải bài.
class DrawnCard {
  const DrawnCard({required this.card, required this.isReversed, required this.position});

  final TarotCard card;
  final bool isReversed;
  final String position;

  String get orientation => isReversed ? 'Đảo ngược' : 'Chiều xuôi';
  String get meaning => isReversed ? card.meaningRev : card.meaningUp;

  factory DrawnCard.fromJson(Map<String, dynamic> j) => DrawnCard(
        card: TarotCard.fromJson(Map<String, dynamic>.from(j['card'] as Map)),
        isReversed: j['isReversed'] == true,
        position: j['position'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'card': card.toJson(), 'isReversed': isReversed, 'position': position};
}

/// Một lần trải bài đã lưu (lần gần nhất + lịch sử).
class TarotReading {
  const TarotReading({
    required this.question,
    required this.cards,
    required this.timestamp,
    this.result,
  });

  final String question;
  final List<DrawnCard> cards;

  /// Luận giải AI (markdown); null khi offline / hết lượt.
  final String? result;
  final int timestamp;

  bool get hasResult => result != null && result!.trim().isNotEmpty;

  TarotReading withResult(String r) =>
      TarotReading(question: question, cards: cards, timestamp: timestamp, result: r);

  static TarotReading? tryParse(Object? raw) {
    try {
      final j = Map<String, dynamic>.from(raw as Map);
      final cards = (j['drawnCards'] as List)
          .map((e) => DrawnCard.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      // Web chỉ khôi phục khi đủ đúng 3 lá.
      if (cards.length != 3) return null;
      return TarotReading(
        question: j['question'] as String? ?? '',
        cards: cards,
        result: j['readingResult'] as String?,
        timestamp: (j['timestamp'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  /// Cùng tên field với `localStorage["locdaunam_last_tarot_reading"]` của web.
  Map<String, dynamic> toJson() => {
        'question': question,
        'drawnCards': cards.map((c) => c.toJson()).toList(),
        'readingResult': result,
        'timestamp': timestamp,
      };
}

/// `GET /payment/quota` → `data`.
class TarotQuota {
  const TarotQuota({required this.freeTarotRemaining, required this.balance, required this.canReadTarot});

  final int freeTarotRemaining;
  final int balance;
  final bool canReadTarot;

  factory TarotQuota.fromJson(Map<String, dynamic> j) => TarotQuota(
        freeTarotRemaining: (j['freeTarotRemaining'] as num?)?.toInt() ?? 0,
        balance: (j['balance'] as num?)?.toInt() ?? 0,
        canReadTarot: j['canReadTarot'] != false,
      );
}

/// Bài viết cuối trang /tarot (trích từ HTML bằng crawler → page.json).
class TarotArticle {
  const TarotArticle({required this.title, required this.subtitle, required this.blocks});

  final String title;
  final String subtitle;

  /// Mỗi block: `{type: p|li|h3, text, strong?}`.
  final List<Map<String, dynamic>> blocks;

  factory TarotArticle.fromJson(Map<String, dynamic> j) => TarotArticle(
        title: j['title'] as String? ?? '',
        subtitle: j['subtitle'] as String? ?? '',
        blocks: ((j['blocks'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
      );
}
