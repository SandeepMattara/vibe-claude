import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/routes.dart';
import '../../../core/api/api_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../data/news_repository.dart';

/// Đường dẫn của web không có màn tương ứng trong app — không hiển thị thành liên kết.
const _hiddenPaths = {'/tet-viet-xua'};

/// Route trong app trùng tên với đường dẫn trên web.
const _appRoutes = {
  AppRoutes.calendar,
  AppRoutes.tet2027,
  AppRoutes.haiLoc,
  AppRoutes.khaiBut,
  AppRoutes.tienTao,
  AppRoutes.tarot,
  AppRoutes.tuVi2026,
  AppRoutes.games,
  AppRoutes.caro,
  AppRoutes.bauCua,
  AppRoutes.news,
  AppRoutes.privacy,
};

bool isHiddenHref(String href) => _hiddenPaths.contains(_sitePath(href) ?? href);

/// Đổi URL tuyệt đối của chính website về đường dẫn (`/lich-am`); null nếu là trang ngoài.
String? _sitePath(String href) {
  if (href.startsWith('/')) return href.split('#').first.split('?').first;
  final uri = Uri.tryParse(href);
  final site = Uri.parse(ApiConfig.siteUrl);
  if (uri != null && uri.host.replaceFirst('www.', '') == site.host) {
    return uri.path.isEmpty ? '/' : uri.path;
  }
  return null;
}

/// Mở một liên kết lấy từ nội dung web: ưu tiên màn hình tương ứng trong app,
/// còn lại mở bằng trình duyệt.
Future<void> openWebHref(BuildContext context, String href) async {
  final nav = Navigator.of(context);
  var path = _sitePath(href);
  if (path != null) {
    if (path.length > 1 && path.endsWith('/')) path = path.substring(0, path.length - 1);
    if (path == '/') {
      nav.popUntil((r) => r.isFirst);
      return;
    }
    if (path.startsWith('/tin-tuc/')) {
      await nav.pushNamed(AppRoutes.newsDetail, arguments: path.substring('/tin-tuc/'.length));
      return;
    }
    final year = RegExp(r'^/lich-van-nien-(\d{4})$').firstMatch(path);
    if (year != null) {
      await nav.pushNamed(AppRoutes.vanNien, arguments: int.parse(year.group(1)!));
      return;
    }
    if (_appRoutes.contains(path)) {
      await nav.pushNamed(path);
      return;
    }
    if (_hiddenPaths.contains(path)) return;
  }
  final uri = Uri.tryParse(path != null ? '${ApiConfig.siteUrl}$path' : href);
  if (uri == null) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Không có trình duyệt / URL hỏng: bỏ qua, không làm phiền người đọc.
  }
}

/// Vẽ danh sách block (bài viết, trang giới thiệu, chính sách) bằng widget gốc.
class ContentBlocks extends StatefulWidget {
  const ContentBlocks(this.blocks, {super.key});

  final List<ContentBlock> blocks;

  @override
  State<ContentBlocks> createState() => _ContentBlocksState();
}

class _ContentBlocksState extends State<ContentBlocks> {
  // Mục lục trỏ tới tiêu đề theo `id` -> cần key để cuộn tới.
  final _anchors = <String, GlobalKey>{};
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  void _clearRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  void _jumpTo(String anchor) {
    final ctx = _anchors[anchor]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeOut, alignment: .05);
    }
  }

  @override
  Widget build(BuildContext context) {
    _clearRecognizers();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _column(widget.blocks, _Tone.normal),
    );
  }

  List<Widget> _column(List<ContentBlock> blocks, _Tone tone, {bool compact = false}) {
    final out = <Widget>[];
    for (final b in blocks) {
      final w = _block(b, tone);
      if (w == null) continue;
      if (out.isNotEmpty) {
        final gap = switch (b['t']) {
          'h' => compact ? 12.0 : ((b['level'] as int? ?? 2) <= 2 ? 30.0 : 22.0),
          _ => compact ? 8.0 : 14.0,
        };
        out.add(SizedBox(height: gap));
      }
      out.add(w);
    }
    return out;
  }

  Widget? _block(ContentBlock b, _Tone tone) {
    switch (b['t']) {
      case 'h':
        return _heading(b, tone);
      case 'p':
        return _paragraph(b, tone);
      case 'ul':
      case 'ol':
        return _list(b, tone);
      case 'toc':
        return _toc(b);
      case 'table':
        return _TableBlock(b, spanBuilder: (s, style) => _spans(s, style, tone));
      case 'img':
        return _image(b);
      case 'links':
        return _links(b, tone);
      case 'box':
        return _box(b);
    }
    return null;
  }

  Widget _heading(ContentBlock b, _Tone tone) {
    final level = b['level'] as int? ?? 2;
    final text = b['text'] as String? ?? '';
    final id = b['id'] as String?;
    final style = switch (level) {
      2 => AppText.serif(size: tone == _Tone.normal ? 23 : 19, color: tone.ink, height: 1.25),
      3 => AppText.serif(size: 18.5, color: tone.ink, height: 1.3),
      _ => AppText.sans(size: 16, weight: FontWeight.w700, color: tone.ink, height: 1.35),
    };
    return Text(text, key: id == null ? null : _anchors.putIfAbsent(id, GlobalKey.new), style: style);
  }

  List<InlineSpan> _spans(Object? raw, TextStyle base, _Tone tone) {
    final out = <InlineSpan>[];
    for (final s in raw as List? ?? const []) {
      final m = s as Map;
      var style = base;
      if (m['b'] == 1) style = style.copyWith(fontWeight: FontWeight.w700, color: tone.ink);
      if (m['i'] == 1) style = style.copyWith(fontStyle: FontStyle.italic);
      final href = m['href'] as String?;
      GestureRecognizer? tap;
      if (href != null && href.isNotEmpty && !isHiddenHref(href)) {
        style = style.copyWith(
          color: tone.link,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.underline,
          decorationColor: tone.link.withValues(alpha: .5),
        );
        final r = TapGestureRecognizer()..onTap = () => openWebHref(context, href);
        _recognizers.add(r);
        tap = r;
      }
      out.add(TextSpan(text: m['x'] as String? ?? '', style: style, recognizer: tap));
    }
    return out;
  }

  Widget _paragraph(ContentBlock b, _Tone tone) {
    final kind = b['style'] as String?;
    final base = AppText.sans(size: 16, color: tone.body, height: 1.65);
    switch (kind) {
      case 'eyebrow':
        return Text.rich(TextSpan(children: _spans(b['spans'], AppText.eyebrow.copyWith(color: tone.link), tone)));
      case 'small':
        return Text.rich(TextSpan(children: _spans(b['spans'], base.copyWith(fontSize: 14, height: 1.6), tone)));
      case 'lead':
        return Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceWarm,
            border: Border(left: BorderSide(color: AppColors.primaryDeep, width: 4)),
          ),
          child: Text.rich(TextSpan(
            children: _spans(b['spans'], base.copyWith(fontSize: 17, fontStyle: FontStyle.italic), tone),
          )),
        );
      case 'note':
        return Container(
          padding: const EdgeInsets.only(top: 18),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
          child: Text.rich(
            TextSpan(children: _spans(b['spans'], base.copyWith(fontStyle: FontStyle.italic), tone)),
            textAlign: TextAlign.center,
          ),
        );
    }
    return Text.rich(TextSpan(children: _spans(b['spans'], base, tone)));
  }

  Widget _list(ContentBlock b, _Tone tone) {
    final ordered = b['t'] == 'ol';
    final items = b['items'] as List? ?? const [];
    final base = AppText.sans(size: 16, color: tone.body, height: 1.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28,
                  child: ordered
                      ? Text('${i + 1}.', style: base.copyWith(fontWeight: FontWeight.w700, color: tone.link))
                      : Padding(
                          padding: const EdgeInsets.only(top: 10, left: 6),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(color: tone.link, shape: BoxShape.circle),
                            ),
                          ),
                        ),
                ),
                Expanded(child: Text.rich(TextSpan(children: _spans(items[i], base, tone)))),
              ],
            ),
          ),
      ],
    );
  }

  Widget _toc(ContentBlock b) {
    final items = (b['items'] as List? ?? const []).cast<Map>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final it in items)
          InkWell(
            onTap: () => _jumpTo(it['anchor'] as String? ?? ''),
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    it['text'] as String? ?? '',
                    style: AppText.sans(size: 15, weight: FontWeight.w600, color: AppColors.primaryDark, height: 1.4),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _image(ContentBlock b) {
    final src = b['src'] as String? ?? '';
    final caption = b['caption'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.asset(
            src,
            fit: BoxFit.cover,
            semanticLabel: b['alt'] as String?,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
        if (caption != null && caption.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(caption,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(fontStyle: FontStyle.italic, color: AppColors.inkSoft)),
        ],
      ],
    );
  }

  Widget? _links(ContentBlock b, _Tone tone) {
    final items = NewsLink.listFrom(b['items']).where((l) => !isHiddenHref(l.href)).toList();
    if (items.isEmpty) return null;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < items.length; i++)
          _LinkButton(
            label: items[i].text,
            // Trong khung CTA: nút đầu đậm để nổi trên nền vàng.
            filled: tone == _Tone.cta && i == 0,
            onTap: () => openWebHref(context, items[i].href),
          ),
      ],
    );
  }

  Widget? _box(ContentBlock b) {
    final tone = switch (b['tone']) {
      'cta' => _Tone.cta,
      'warn' => _Tone.warn,
      'plain' => _Tone.plain,
      _ => _Tone.info,
    };
    final children = _column(
      [for (final x in b['blocks'] as List? ?? const []) Map<String, dynamic>.from(x as Map)],
      tone,
      compact: true,
    );
    if (children.isEmpty) return null;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tone.fill,
        gradient: tone == _Tone.cta ? AppColors.heroGradient : null,
        borderRadius: BorderRadius.circular(16),
        border: tone == _Tone.cta ? null : Border.all(color: tone.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

/// Bảng màu chữ/nền theo loại khung chứa.
enum _Tone {
  normal,
  info,
  warn,
  plain,
  cta;

  Color get ink => this == cta ? AppColors.onPrimary : AppColors.ink;
  Color get body => this == cta ? AppColors.onPrimary : AppColors.inkSoft;
  Color get link => switch (this) {
        cta => AppColors.onPrimary,
        warn => AppColors.tetRed,
        _ => AppColors.primaryDark,
      };
  Color get fill => switch (this) {
        warn => AppColors.tetRed.withValues(alpha: .05),
        plain => AppColors.surface,
        _ => AppColors.surfaceWarm,
      };
  Color get border => this == warn ? AppColors.tetRed.withValues(alpha: .25) : AppColors.line;
}

class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.label, required this.onTap, this.filled = false});

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final text = AppText.sans(size: 14.5, weight: FontWeight.w700);
    const shape = StadiumBorder();
    const size = Size(0, 46);
    const pad = EdgeInsets.symmetric(horizontal: 18);
    if (filled) {
      return FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.onPrimary,
          foregroundColor: AppColors.primaryBright,
          minimumSize: size,
          padding: pad,
          shape: shape,
          textStyle: text,
        ),
        child: Text(label),
      );
    }
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.surface.withValues(alpha: .6),
        side: BorderSide(color: AppColors.lineStrong),
        minimumSize: size,
        padding: pad,
        shape: shape,
        textStyle: text,
      ),
      child: Text(label),
    );
  }
}

/// Bảng: cột rộng tối thiểu 150, tràn thì cuộn ngang (như `overflow-x-auto` của web).
class _TableBlock extends StatelessWidget {
  const _TableBlock(this.block, {required this.spanBuilder});

  final ContentBlock block;
  final List<InlineSpan> Function(Object? spans, TextStyle style) spanBuilder;

  @override
  Widget build(BuildContext context) {
    final head = block['head'] as List? ?? const [];
    final rows = block['rows'] as List? ?? const [];
    final caption = block['caption'] as String?;
    final rowHeader = block['rowHeader'] == true;
    var cols = 0;
    for (final r in [...head, ...rows]) {
      if ((r as List).length > cols) cols = r.length;
    }
    if (cols == 0) return const SizedBox.shrink();
    final cell = AppText.sans(size: 14, color: AppColors.inkSoft, height: 1.5);
    final strong = cell.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink);

    TableRow row(List cells, {required bool header}) => TableRow(
          decoration: BoxDecoration(color: header ? AppColors.bgAlt : null),
          children: [
            for (var i = 0; i < cols; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: i < cells.length
                    ? Text.rich(TextSpan(children: spanBuilder(cells[i], header || (rowHeader && i == 0) ? strong : cell)))
                    : const SizedBox.shrink(),
              ),
          ],
        );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (caption != null && caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Text(caption, style: strong),
            ),
          LayoutBuilder(builder: (context, c) {
            final colWidth = (c.maxWidth / cols).clamp(150.0, double.infinity);
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: colWidth * cols,
                child: Table(
                  defaultVerticalAlignment: TableCellVerticalAlignment.top,
                  border: TableBorder(horizontalInside: BorderSide(color: AppColors.line)),
                  children: [
                    for (final r in head) row(r as List, header: true),
                    for (final r in rows) row(r as List, header: false),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// Thân bài dạng HTML — chỉ dùng cho bài vừa lấy từ web, chưa có bản block đóng gói.
class ArticleHtml extends StatelessWidget {
  const ArticleHtml(this.html, {super.key});

  final String html;

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context) {
    final serif = AppText.serif().fontFamily ?? 'serif';
    return HtmlWidget(
      html,
      baseUrl: Uri.parse(ApiConfig.siteUrl),
      textStyle: AppText.sans(size: 16, color: AppColors.inkSoft, height: 1.65),
      customStylesBuilder: (e) => switch (e.localName) {
        'h2' => {'font-family': serif, 'font-size': '23px', 'color': _hex(AppColors.ink), 'margin': '26px 0 10px'},
        'h3' => {'font-family': serif, 'font-size': '18.5px', 'color': _hex(AppColors.ink), 'margin': '20px 0 8px'},
        'h4' => {'font-size': '16px', 'font-weight': '700', 'color': _hex(AppColors.ink)},
        'strong' || 'b' => {'color': _hex(AppColors.ink), 'font-weight': '700'},
        'a' => {'color': _hex(AppColors.primaryDark), 'font-weight': '700'},
        'th' => {'background-color': _hex(AppColors.bgAlt), 'color': _hex(AppColors.ink), 'padding': '10px'},
        'td' => {'padding': '10px', 'border': '1px solid ${_hex(AppColors.line)}'},
        'figcaption' => {'font-size': '13px', 'font-style': 'italic', 'text-align': 'center'},
        'time' when e.parent?.localName == 'header' => {'font-size': '13px'},
        _ => null,
      },
      onTapUrl: (url) async {
        if (url.startsWith('#')) return false;
        await openWebHref(context, url);
        return true;
      },
      onErrorBuilder: (_, _, _) => const SizedBox.shrink(),
      onLoadingBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }
}
