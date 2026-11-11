import 'package:flutter/material.dart';

/// Hiển thị văn bản luận giải dạng "markdown nhẹ": đoạn cách nhau bằng dòng trống,
/// `**đậm**`, `*nghiêng*`, dòng bắt đầu bằng `- ` / `• ` là gạch đầu dòng, `#` là tiêu đề nhỏ.
class ReadingText extends StatelessWidget {
  const ReadingText(this.text, {super.key, required this.style, this.gap = 12});

  final String text;
  final TextStyle style;
  final double gap;

  static final _inline = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*');
  static final _bullet = RegExp(r'^\s*(?:[-•]|\*(?=\s))\s+');
  static final _heading = RegExp(r'^\s*#{1,6}\s+');

  static List<InlineSpan> _spans(String s) {
    final out = <InlineSpan>[];
    var last = 0;
    for (final m in _inline.allMatches(s)) {
      if (m.start > last) out.add(TextSpan(text: s.substring(last, m.start)));
      out.add(m.group(1) != null
          ? TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w700))
          : TextSpan(text: m.group(2), style: const TextStyle(fontStyle: FontStyle.italic)));
      last = m.end;
    }
    if (last < s.length) out.add(TextSpan(text: s.substring(last)));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final blocks = <Widget>[];
    for (final para in text.split(RegExp(r'\n\s*\n'))) {
      final lines = para.split('\n').where((l) => l.trim().isNotEmpty).toList();
      if (lines.isEmpty) continue;
      final plain = <String>[];
      void flush() {
        if (plain.isEmpty) return;
        blocks.add(Text.rich(TextSpan(children: _spans(plain.join(' '))), style: style));
        plain.clear();
      }

      for (final line in lines) {
        if (_bullet.hasMatch(line)) {
          flush();
          blocks.add(Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('•  ', style: style),
              Expanded(child: Text.rich(TextSpan(children: _spans(line.replaceFirst(_bullet, ''))), style: style)),
            ],
          ));
        } else if (_heading.hasMatch(line)) {
          flush();
          blocks.add(Text.rich(
            TextSpan(children: _spans(line.replaceFirst(_heading, ''))),
            style: style.copyWith(fontWeight: FontWeight.w700),
          ));
        } else {
          plain.add(line.trim());
        }
      }
      flush();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, b) in blocks.indexed) ...[if (i > 0) SizedBox(height: gap), b],
      ],
    );
  }
}
