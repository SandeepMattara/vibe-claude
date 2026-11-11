// Bộ tách markdown tối giản cho bài luận giải AI (web dùng react-markdown trong chunk
// `1n99zqto35vyj.js`). Chỉ hỗ trợ những gì worker thực sự trả về: heading, đường kẻ,
// danh sách, trích dẫn, đoạn văn, **đậm**, *nghiêng*, `code`.

enum MdBlockType { heading, paragraph, bullet, ordered, quote, rule }

class MdSpan {
  const MdSpan(this.text, {this.bold = false, this.italic = false, this.code = false});

  final String text;
  final bool bold;
  final bool italic;
  final bool code;
}

class MdBlock {
  const MdBlock(this.type, {this.spans = const [], this.level = 0, this.marker = ''});

  final MdBlockType type;
  final List<MdSpan> spans;

  /// Cấp heading (1–6).
  final int level;

  /// Số thứ tự của mục danh sách đánh số ("1.").
  final String marker;

  String get plain => spans.map((s) => s.text).join();
}

abstract final class TarotMarkdownParser {
  static final _heading = RegExp(r'^\s{0,3}(#{1,6})\s+(.*?)\s*#*\s*$');
  static final _rule = RegExp(r'^\s{0,3}([-*_])(\s*\1){2,}\s*$');
  static final _bullet = RegExp(r'^\s*[-*+•]\s+(.*)$');
  static final _ordered = RegExp(r'^\s*(\d+)[.)]\s+(.*)$');
  static final _quote = RegExp(r'^\s*>\s?(.*)$');
  static final _inline = RegExp(
    r'\*\*\*(.+?)\*\*\*|\*\*(.+?)\*\*|__(.+?)__|\*(?!\s)(.+?)(?<!\s)\*|`([^`]+)`',
    dotAll: true,
  );

  static List<MdBlock> parse(String source) {
    final blocks = <MdBlock>[];
    final para = <String>[];
    final quote = <String>[];

    void flush() {
      if (para.isNotEmpty) {
        blocks.add(MdBlock(MdBlockType.paragraph, spans: inline(para.join(' '))));
        para.clear();
      }
      if (quote.isNotEmpty) {
        blocks.add(MdBlock(MdBlockType.quote, spans: inline(quote.join(' '))));
        quote.clear();
      }
    }

    for (final raw in source.replaceAll('\r\n', '\n').split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        flush();
        continue;
      }
      final h = _heading.firstMatch(line);
      if (h != null) {
        flush();
        blocks.add(MdBlock(MdBlockType.heading, level: h.group(1)!.length, spans: inline(h.group(2)!)));
        continue;
      }
      if (_rule.hasMatch(line)) {
        flush();
        blocks.add(const MdBlock(MdBlockType.rule));
        continue;
      }
      final b = _bullet.firstMatch(line);
      if (b != null) {
        flush();
        blocks.add(MdBlock(MdBlockType.bullet, spans: inline(b.group(1)!)));
        continue;
      }
      final o = _ordered.firstMatch(line);
      if (o != null) {
        flush();
        blocks.add(MdBlock(MdBlockType.ordered, marker: '${o.group(1)}.', spans: inline(o.group(2)!)));
        continue;
      }
      final q = _quote.firstMatch(line);
      if (q != null) {
        if (para.isNotEmpty) flush();
        quote.add(q.group(1)!.trim());
        continue;
      }
      if (quote.isNotEmpty) flush();
      para.add(line.trim());
    }
    flush();
    return blocks;
  }

  /// Tách đậm/nghiêng lồng nhau thành các đoạn phẳng.
  static List<MdSpan> inline(String text, {bool bold = false, bool italic = false}) {
    final out = <MdSpan>[];
    var pos = 0;
    for (final m in _inline.allMatches(text)) {
      if (m.start > pos) {
        out.add(MdSpan(text.substring(pos, m.start), bold: bold, italic: italic));
      }
      if (m.group(1) != null) {
        out.addAll(inline(m.group(1)!, bold: true, italic: true));
      } else if (m.group(2) != null || m.group(3) != null) {
        out.addAll(inline((m.group(2) ?? m.group(3))!, bold: true, italic: italic));
      } else if (m.group(4) != null) {
        out.addAll(inline(m.group(4)!, bold: bold, italic: true));
      } else {
        out.add(MdSpan(m.group(5)!, bold: bold, italic: italic, code: true));
      }
      pos = m.end;
    }
    if (pos < text.length) out.add(MdSpan(text.substring(pos), bold: bold, italic: italic));
    return out;
  }
}
