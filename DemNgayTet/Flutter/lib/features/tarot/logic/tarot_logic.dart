// Logic Tarot thuần Dart — port từ chunk web `1n99zqto35vyj.js` (component trang /tarot).
import 'dart:math';

import '../data/tarot_models.dart';

abstract final class TarotLogic {
  /// Web: `position:["Quá khứ","Hiện tại","Tương lai"][t]`.
  static const positions = ['Quá khứ', 'Hiện tại', 'Tương lai'];

  /// Web: `isReversed: Math.random() > .7` → 30% đảo ngược.
  static bool rollReversed(Random r) => r.nextDouble() > .7;

  /// Gán chiều + vị trí cho 3 lá theo đúng thứ tự server trả về.
  static List<DrawnCard> assign(List<TarotCard> cards, Random r) => [
        for (var i = 0; i < cards.length && i < positions.length; i++)
          DrawnCard(card: cards[i], isReversed: rollReversed(r), position: positions[i]),
      ];

  /// Rút 3 lá khác nhau từ bộ bài cục bộ (web rút phía server qua
  /// `GET /cards/random?count=3`; app chạy offline nên rút trên máy, xác suất đều).
  static List<TarotCard> localDraw(List<TarotCard> deck, Random r, {int count = 3}) {
    final pool = List<TarotCard>.of(deck)..shuffle(r);
    return pool.take(count).toList();
  }

  /// Lá bài của ngày: cố định theo ngày dương lịch (cùng ngày → cùng lá, cùng chiều).
  /// Tính năng thêm của app, web không có.
  static DrawnCard cardOfDay(List<TarotCard> deck, DateTime day) {
    final r = Random(day.year * 10000 + day.month * 100 + day.day);
    return DrawnCard(
      card: deck[r.nextInt(deck.length)],
      isReversed: rollReversed(r),
      position: 'Hôm nay',
    );
  }

  /// Tìm lá bài ứng với một tiêu đề trong bài luận giải (web chèn thẻ lá bài
  /// ngay dưới heading h1–h4). Giữ nguyên thứ tự kiểm tra của JS.
  static DrawnCard? matchHeading(String heading, List<DrawnCard> drawn) {
    if (drawn.length < 3) return null;
    final t = heading.toLowerCase();
    if (t.contains('quá khứ') || t.contains('lá 1') || t.contains('lá thứ nhất') || t.contains('lá đầu')) {
      return drawn[0];
    }
    if (t.contains('hiện tại') || t.contains('lá 2') || t.contains('lá thứ hai')) return drawn[1];
    if (t.contains('tương lai') || t.contains('lá 3') || t.contains('lá thứ ba')) return drawn[2];
    for (final d in drawn) {
      if (t.contains(d.card.name.toLowerCase())) return d;
    }
    return null;
  }

  /// Dữ liệu API còn sót chuỗi escape dạng chữ (`\n`, `\"`) — chỉ làm sạch khi hiển thị,
  /// dữ liệu trong deck.json vẫn giữ nguyên văn của API.
  static String displayText(String? s) =>
      (s ?? '').replaceAll(r'\n', '\n\n').replaceAll(r'\"', '"').trim();

  /// Bỏ ký hiệu markdown để chia sẻ dạng văn bản thuần.
  static String plainText(String md) => md
      .replaceAll(RegExp(r'^\s*#{1,6}\s*', multiLine: true), '')
      .replaceAll(RegExp(r'^\s*([-*_])\1{2,}\s*$', multiLine: true), '')
      .replaceAll(RegExp(r'\*{1,3}|`'), '')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();

  static String shareText(TarotReading r, {required String siteUrl}) {
    final b = StringBuffer('Trải bài Tarot ba lá — Lộc Đầu Năm\n');
    if (r.question.trim().isNotEmpty) b.writeln('Câu hỏi: ${r.question.trim()}');
    b.writeln();
    for (final d in r.cards) {
      b.writeln('${d.position}: ${d.card.name} (${d.orientation})');
    }
    if (r.hasResult) {
      b
        ..writeln()
        ..writeln(plainText(r.result!));
    }
    b
      ..writeln()
      ..write('$siteUrl/tarot');
    return b.toString();
  }
}
