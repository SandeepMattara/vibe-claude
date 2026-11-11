// Ghép bài luận giải Tarot ngay trên máy (thay cho `/ai/tarot` của web).
// Dựa trên luật + câu mẫu trong `assets/tarot/reading_parts.json`; cùng đầu vào
// (câu hỏi, chủ đề, 3 lá + chiều) luôn cho cùng kết quả. Cấu trúc mục bám theo
// bài mẫu của web: mở đầu nghiêng → I/II/III từng lá → IV kết nối → lời nhắn.
import '../data/tarot_models.dart';

class ReadingComposer {
  ReadingComposer(this.parts);

  final Map<String, dynamic> parts;

  List<Map<String, dynamic>> get topics =>
      (parts['topics'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  /// Chủ đề: ưu tiên chủ đề người dùng chọn, không thì dò từ khoá trong câu hỏi.
  Map<String, dynamic> topicFor(String question, String? topicId) {
    final all = topics;
    if (topicId != null) {
      for (final t in all) {
        if (t['id'] == topicId) return t;
      }
    }
    final q = question.toLowerCase();
    for (final t in all) {
      for (final k in (t['keywords'] as List)) {
        if (q.contains(k as String)) return t;
      }
    }
    return all.firstWhere((t) => t['id'] == 'general', orElse: () => all.last);
  }

  /// Hash ổn định (FNV-1a) — không dùng String.hashCode vì có thể đổi giữa các bản Dart.
  static int _hash(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h;
  }

  /// Từ khoá tiếng Việt của một lá theo chiều.
  String keywords(TarotCard c, bool reversed, {bool withDomain = true}) {
    final key = reversed ? 'rev' : 'up';
    if (c.isMajor) {
      final m = (parts['majors'] as Map)[c.id] as Map?;
      if (m != null) return m[key] as String;
    }
    final rank = (parts['ranks'] as Map)[c.value?.toLowerCase()] as Map?;
    final suit = (parts['suits'] as Map)[c.suit] as Map?;
    if (rank != null && suit != null) {
      // Trong bài luận giải, câu về bộ bài đã nói lĩnh vực → bỏ để khỏi lặp.
      return withDomain ? '${rank[key]} trong ${suit['domain']}' : rank[key] as String;
    }
    return reversed ? 'năng lượng bị chặn lại' : 'một thông điệp cần lắng nghe';
  }

  String compose({required String question, String? topicId, required List<DrawnCard> cards}) {
    final topic = topicFor(question, topicId);
    final seed = _hash('${question.trim().toLowerCase()}|${topic['id']}|'
        '${cards.map((d) => '${d.card.id}${d.isReversed ? 'r' : 'u'}').join(',')}');
    var salt = 0;
    String pick(Object? list) {
      final l = list as List;
      salt++;
      return l[(seed ~/ (salt * 7 + 1) + salt) % l.length] as String;
    }

    String fill(String t, Map<String, String> v) =>
        t.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => v[m.group(1)] ?? m.group(0)!);

    final focus = topic['focus'] as String;
    final b = StringBuffer()
      ..writeln(fill(pick(parts['intro']), {'focus': focus}))
      ..writeln()
      ..writeln('---');

    final kws = <String>[];
    final positions = parts['positions'] as Map;
    for (final d in cards) {
      final kw = keywords(d.card, d.isReversed, withDomain: false);
      kws.add(kw.split(',').first.trim());
      final p = positions[d.position] as Map? ?? positions.values.first as Map;
      final v = {'name': d.card.name, 'orient': d.orientation.toLowerCase(), 'kw': kw, 'focus': focus};
      b
        ..writeln()
        ..writeln('## ${p['heading']}: ${d.card.name} (${d.isReversed ? 'Ngược' : 'Xuôi'})')
        ..writeln()
        ..write(fill(pick(p['frame']), v));
      if (d.card.isMajor) {
        b.write(' ${pick(parts['majorLine'])}');
      } else {
        final s = (parts['suits'] as Map)[d.card.suit] as Map?;
        if (s != null) {
          b.write(' ${fill(pick(parts['suitLine']), {'suit': s['name'], 'element': s['element'], 'domain': s['domain']})}');
        }
      }
      if (d.isReversed) b.write(' ${pick(parts['reversedLine'])}');
      b.writeln();
    }

    // Tổng hợp: số lá Ẩn Chính, bộ chiếm ưu thế, số lá ngược, mạch quá khứ → tương lai.
    final syn = parts['synthesis'] as Map;
    final majors = cards.where((d) => d.card.isMajor).length;
    final reversed = cards.where((d) => d.isReversed).length;
    final suitCount = <String, int>{};
    for (final d in cards) {
      if (d.card.suit != null) suitCount[d.card.suit!] = (suitCount[d.card.suit!] ?? 0) + 1;
    }
    b
      ..writeln()
      ..writeln('---')
      ..writeln()
      ..writeln('## ${parts['synthesisHeading']}')
      ..writeln()
      ..write('${syn['majors$majors']} ');
    final dom = suitCount.entries.where((e) => e.value >= 2).toList();
    if (dom.isNotEmpty) {
      final s = (parts['suits'] as Map)[dom.first.key] as Map;
      b.write('${fill(syn['suitDominant'] as String, {'suit': s['name'], 'domain': s['domain']})} ');
    }
    b
      ..writeln(syn['rev$reversed'])
      ..writeln();
    if (kws.length == 3) {
      b.writeln(fill(pick(syn['flow']), {'k0': '**${kws[0]}**', 'k1': '**${kws[1]}**', 'k2': '**${kws[2]}**'}));
    }

    b
      ..writeln()
      ..writeln('## ${parts['adviceHeading']}')
      ..writeln()
      ..writeln(pick(topic['advice']))
      ..writeln()
      ..writeln(pick(parts['closing']));
    return b.toString().trim();
  }
}
