import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'data/loi_chua.dart';

String _fmtDate(DateTime d) =>
    '${['Chúa Nhật', 'Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy'][d.weekday % 7]}, '
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Màu nhấn lịch Công Giáo: tím (sáng) / cam (tối).
Color catholicAccent(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? const Color(0xFFFF6D00) : const Color(0xFF7B1FA2);

/// Thẻ "Lời Chúa hôm nay": tiêu đề + câu Lời Chúa nổi bật, chạm để đọc toàn bài.
class LoiChuaTodayCard extends StatefulWidget {
  const LoiChuaTodayCard({super.key});

  @override
  State<LoiChuaTodayCard> createState() => _LoiChuaTodayCardState();
}

class _LoiChuaTodayCardState extends State<LoiChuaTodayCard> {
  late Future<LoiChuaArticle> _future = fetchLoiChuaToday();

  @override
  Widget build(BuildContext context) {
    final accent = catholicAccent(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: FutureBuilder<LoiChuaArticle>(
        future: _future,
        builder: (context, snap) {
          Widget child;
          if (snap.hasError) {
            child = Row(
              children: [
                Icon(Icons.wifi_off, size: 18, color: AppColors.inkMuted),
                const SizedBox(width: 8),
                Expanded(child: Text('Không tải được Lời Chúa hôm nay.', style: AppText.caption)),
                TextButton(
                  onPressed: () => setState(() => _future = fetchLoiChuaToday()),
                  style: TextButton.styleFrom(foregroundColor: accent),
                  child: const Text('Thử lại'),
                ),
              ],
            );
          } else if (!snap.hasData) {
            child = Row(
              children: [
                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: accent)),
                const SizedBox(width: 10),
                Text('Đang tải Lời Chúa hôm nay…', style: AppText.caption),
              ],
            );
          } else {
            final a = snap.data!;
            child = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.menu_book_outlined, size: 16, color: accent),
                    const SizedBox(width: 6),
                    Text(
                      'LỜI CHÚA HÔM NAY',
                      style: AppText.sans(size: 11.5, weight: FontWeight.w800, color: accent, spacing: 1),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(a.title, style: AppText.bodyStrong.copyWith(fontSize: 15)),
                if (a.verse.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  VerseBox(verse: a.verse, maxLines: 4),
                ],
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('Đọc toàn bài →', style: AppText.sans(size: 12.5, weight: FontWeight.w700, color: accent)),
                ),
              ],
            );
          }
          return InkWell(
            onTap: snap.hasData ? () => openLoiChuaReader(context, snap.data!.url) : null,
            child: Padding(padding: const EdgeInsets.all(14), child: child),
          );
        },
      ),
    );
  }
}

void openLoiChuaReader(BuildContext context, String url) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => LoiChuaReader(url: url)));

/// Câu Lời Chúa nổi bật — dòng tham chiếu "(Lc 15,10)" in nhỏ bên dưới.
class VerseBox extends StatelessWidget {
  const VerseBox({super.key, required this.verse, this.scale = 1, this.maxLines});

  final String verse;
  final double scale;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final accent = catholicAccent(context);
    final lines = verse.split('\n');
    final ref = lines.length > 1 && lines.last.startsWith('(') ? lines.removeLast() : null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: accent, width: 4)),
      ),
      child: Column(
        children: [
          Text(
            lines.join('\n'),
            textAlign: TextAlign.center,
            maxLines: maxLines,
            overflow: maxLines == null ? null : TextOverflow.ellipsis,
            style: AppText.serif(size: 16 * scale, weight: FontWeight.w600, color: accent, height: 1.5),
          ),
          if (ref != null) ...[
            const SizedBox(height: 4),
            Text(ref, style: AppText.sans(size: 12.5 * scale, weight: FontWeight.w700, color: accent)),
          ],
        ],
      ),
    );
  }
}

/// Màn đọc toàn bài, chỉnh cỡ chữ (lưu lại cho lần sau).
class LoiChuaReader extends StatefulWidget {
  const LoiChuaReader({super.key, required this.url});

  final String url;

  @override
  State<LoiChuaReader> createState() => _LoiChuaReaderState();
}

class _LoiChuaReaderState extends State<LoiChuaReader> {
  late Future<LoiChuaArticle> _future = fetchLoiChuaArticle(widget.url);
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final s = p.getDouble('lc:scale');
      if (s != null && mounted) setState(() => _scale = s);
    });
  }

  void _zoom(double d) {
    setState(() => _scale = (_scale + d).clamp(0.8, 1.8));
    SharedPreferences.getInstance().then((p) => p.setDouble('lc:scale', _scale));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lời Chúa'),
        actions: [
          IconButton(tooltip: 'Chữ nhỏ', icon: const Icon(Icons.text_decrease), onPressed: () => _zoom(-0.1)),
          IconButton(tooltip: 'Chữ lớn', icon: const Icon(Icons.text_increase), onPressed: () => _zoom(0.1)),
          IconButton(
            tooltip: 'Mở trên web',
            icon: const Icon(Icons.open_in_browser),
            onPressed: () => launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication),
          ),
        ],
      ),
      body: FutureBuilder<LoiChuaArticle>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Không tải được bài viết', style: AppText.body),
                  TextButton(
                    onPressed: () => setState(() => _future = fetchLoiChuaArticle(widget.url, refresh: true)),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final a = snap.data!;
          return SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                if (a.date != null) Text(_fmtDate(a.date!), style: AppText.caption),
                const SizedBox(height: 6),
                Text(a.title, style: AppText.serif(size: 22 * _scale, height: 1.35)),
                if (a.verse.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  VerseBox(verse: a.verse, scale: _scale),
                ],
                const SizedBox(height: 18),
                HtmlWidget(
                  a.bodyHtml,
                  textStyle: AppText.serif(size: 17 * _scale, weight: FontWeight.w400, height: 1.6, color: AppColors.ink),
                  customStylesBuilder: (el) {
                    final css = <String, String>{};
                    if (el.localName == 'p') css['margin'] = '0 0 12px 0';
                    if (el.localName == 'em' || el.localName == 'i' || (el.attributes['style'] ?? '').contains('italic')) {
                      css['font-style'] = 'normal';
                    }
                    if (dark && (el.attributes['style'] ?? '').contains(kLoiChuaRed)) css['color'] = '#FF8A80';
                    return css.isEmpty ? null : css;
                  },
                ),
                const SizedBox(height: 16),
                Text('Nguồn: tgpsaigon.net', style: AppText.caption),
              ],
            ),
          );
        },
      ),
    );
  }
}
