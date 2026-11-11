import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/news_repository.dart';
import 'widgets/content_blocks.dart';
import 'widgets/news_cards.dart';

/// Bài viết Cẩm nang — clone trang `/tin-tuc/<slug>` của locdaunam.com.
class NewsDetailScreen extends StatefulWidget {
  const NewsDetailScreen({super.key, required this.slug});

  final String slug;

  @override
  State<NewsDetailScreen> createState() => _NewsDetailScreenState();
}

class _NewsDetailScreenState extends State<NewsDetailScreen> {
  late Future<({NewsArticle? article, List<NewsArticle> all})> _future = _load();

  Future<({NewsArticle? article, List<NewsArticle> all})> _load() async {
    final all = await NewsRepository.all();
    return (article: await NewsRepository.bySlug(widget.slug), all: all);
  }

  /// Bài không có trong máy: thử hỏi web một lần rồi tải lại.
  Future<void> _retry() async {
    setState(() {
      _future = NewsRepository.refresh(force: true).then((_) => _load());
    });
  }

  void _share(BuildContext anchor, NewsArticle a) {
    // iPad bắt buộc có vị trí neo cho bảng chia sẻ.
    final box = anchor.findRenderObject() as RenderBox?;
    final origin = box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size;
    SharePlus.instance.share(ShareParams(uri: Uri.parse(a.url), subject: a.headline, sharePositionOrigin: origin));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _future,
      builder: (context, snap) {
        final article = snap.data?.article;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Cẩm nang'),
            actions: [
              if (article != null)
                Builder(
                  builder: (ctx) => IconButton(
                    tooltip: 'Chia sẻ bài viết',
                    icon: const Icon(Icons.ios_share),
                    onPressed: () => _share(ctx, article),
                  ),
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            top: false,
            child: snap.connectionState != ConnectionState.done
                ? const Center(child: CircularProgressIndicator())
                : article == null
                    ? Center(
                        child: ContentFrame.reading(
                          child: ErrorRetry(message: 'Không tìm thấy bài viết này.', onRetry: _retry),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.only(top: 16, bottom: 48),
                        child: ContentFrame.reading(child: _body(context, article, snap.data!.all)),
                      ),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, NewsArticle a, List<NewsArticle> all) {
    final big = Responsive.isTablet(context);
    final meta = [
      if ((a.byline ?? '').isNotEmpty) a.byline! else if (a.dateLabel != null) 'Cập nhật ${a.dateLabel}',
      '${a.readingMinutes} phút đọc',
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Eyebrow(a.category, showRule: true),
        const SizedBox(height: 12),
        Text(a.headline, style: AppText.serif(size: big ? 38 : 29, height: 1.18)),
        if ((a.lead ?? '').isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(a.lead!, style: AppText.sans(size: big ? 18.5 : 17, color: AppColors.inkSoft, height: 1.6)),
        ],
        const SizedBox(height: 14),
        Text(meta, style: AppText.caption.copyWith(fontSize: 13.5)),
        const SizedBox(height: 18),
        const Divider(),
        const SizedBox(height: 22),
        if (NewsCover.has(a)) ...[
          NewsCover(a, radius: 18),
          if ((a.imageCaption ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(a.imageCaption!,
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(fontStyle: FontStyle.italic, color: AppColors.inkSoft)),
          ],
          const SizedBox(height: 24),
        ],
        if (a.html != null) ArticleHtml(a.html!) else ContentBlocks(a.blocks),
        const SizedBox(height: 32),
        Align(
          alignment: Alignment.centerLeft,
          child: Builder(
            builder: (ctx) => GhostButton(
              label: 'Chia sẻ bài viết',
              icon: Icons.ios_share,
              onPressed: () => _share(ctx, a),
            ),
          ),
        ),
        ..._related(a, all),
      ],
    );
  }

  /// "Bài liên quan": theo danh sách của web; bài nào web không ghi thì lấy bài cùng nhóm.
  List<Widget> _related(NewsArticle a, List<NewsArticle> all) {
    final bySlug = {for (final x in all) x.slug: x};
    final cards = <Widget>[
      for (final r in a.related)
        if (bySlug.containsKey(r.slug))
          NewsCompactCard(slug: r.slug, title: r.title, label: r.label, excerpt: r.excerpt),
    ];
    if (cards.isEmpty) {
      // cùng nhóm lên trước, giữ thứ tự của web trong từng nhóm
      final others = [
        ...all.where((x) => x.slug != a.slug && x.section == a.section),
        ...all.where((x) => x.slug != a.slug && x.section != a.section),
      ];
      cards.addAll([
        for (final x in others.take(3))
          NewsCompactCard(slug: x.slug, title: x.title, label: x.category, excerpt: x.excerpt),
      ]);
    }
    if (cards.isEmpty) return [];
    return [
      SizedBox(height: 36),
      Divider(),
      SizedBox(height: 24),
      const SectionHeader(title: 'Bài liên quan'),
      const SizedBox(height: 14),
      AdaptiveGrid(minTile: 280, maxColumns: 2, children: cards),
    ];
  }
}
