import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/news_repository.dart';

void openArticle(BuildContext context, String slug) =>
    Navigator.pushNamed(context, AppRoutes.newsDetail, arguments: slug);

/// Ảnh bìa bài viết: ưu tiên asset đóng gói, bài mới lấy từ web thì dùng ảnh mạng.
class NewsCover extends StatelessWidget {
  const NewsCover(this.article, {super.key, this.aspectRatio = 16 / 9, this.radius = 0});

  final NewsArticle article;
  final double aspectRatio;
  final double radius;

  static bool has(NewsArticle a) => a.image != null || a.imageUrl != null;

  @override
  Widget build(BuildContext context) {
    Widget fallback(BuildContext _, Object _, StackTrace? _) => ColoredBox(
          color: AppColors.bgAlt,
          child: Center(child: Icon(Icons.menu_book_outlined, color: AppColors.lineStrong, size: 36)),
        );
    final Widget img = article.image != null
        ? Image.asset(article.image!, fit: BoxFit.cover, errorBuilder: fallback)
        : Image.network(article.imageUrl!, fit: BoxFit.cover, errorBuilder: fallback);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(aspectRatio: aspectRatio, child: img),
    );
  }
}

/// Dòng "01/10/2026 · 3 phút đọc".
class NewsMeta extends StatelessWidget {
  const NewsMeta(this.article, {super.key});

  final NewsArticle article;

  @override
  Widget build(BuildContext context) {
    final parts = [
      if (article.dateLabel != null) article.dateLabel!,
      '${article.readingMinutes} phút đọc',
    ];
    return Text(parts.join(' · '), style: AppText.caption);
  }
}

/// Thẻ bài trong lưới (giống `<article>` trên trang /tin-tuc).
class NewsCard extends StatelessWidget {
  const NewsCard(this.article, {super.key});

  final NewsArticle article;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => openArticle(context, article.slug),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (NewsCover.has(article)) NewsCover(article),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(article.category,
                    style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.primaryDark)),
                const SizedBox(height: 8),
                Text(article.title, style: AppText.serif(size: 19, height: 1.28)),
                const SizedBox(height: 8),
                Text(article.excerpt,
                    maxLines: 4, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(fontSize: 14.5)),
                const SizedBox(height: 12),
                NewsMeta(article),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bài nổi bật đầu trang: ảnh lớn; trên iPad ảnh và chữ đứng cạnh nhau.
class NewsFeaturedCard extends StatelessWidget {
  const NewsFeaturedCard(this.article, {super.key});

  final NewsArticle article;

  @override
  Widget build(BuildContext context) {
    final text = Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Eyebrow('Bài nổi bật · ${article.category}', showRule: true),
          const SizedBox(height: 12),
          Text(article.title, style: AppText.serif(size: Responsive.isTablet(context) ? 28 : 23, height: 1.2)),
          const SizedBox(height: 10),
          Text(article.excerpt, style: AppText.body),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: NewsMeta(article)),
              Text('Đọc bài viết →',
                  style: AppText.sans(size: 14, weight: FontWeight.w700, color: AppColors.primaryDark)),
            ],
          ),
        ],
      ),
    );
    final hasCover = NewsCover.has(article);
    return AppCard(
      padding: EdgeInsets.zero,
      color: AppColors.surfaceWarm,
      borderColor: AppColors.lineStrong,
      radius: 22,
      onTap: () => openArticle(context, article.slug),
      child: LayoutBuilder(builder: (context, c) {
        if (hasCover && c.maxWidth >= 640) {
          return Row(
            children: [
              Expanded(flex: 5, child: NewsCover(article, aspectRatio: 4 / 3)),
              Expanded(flex: 6, child: text),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [if (hasCover) NewsCover(article), text],
        );
      }),
    );
  }
}

/// Dòng bài gọn (dùng cho "Bài liên quan").
class NewsCompactCard extends StatelessWidget {
  const NewsCompactCard({super.key, required this.slug, required this.title, this.label = '', this.excerpt = ''});

  final String slug, title, label, excerpt;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => openArticle(context, slug),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label.isNotEmpty) ...[Eyebrow(label), const SizedBox(height: 6)],
          Text(title, style: AppText.serif(size: 17, height: 1.3)),
          if (excerpt.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(excerpt, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(fontSize: 14)),
          ],
        ],
      ),
    );
  }
}
