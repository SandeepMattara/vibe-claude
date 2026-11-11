import 'package:flutter/material.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/news_repository.dart';
import 'widgets/content_blocks.dart';
import 'widgets/news_cards.dart';

/// Cẩm nang Tết Việt — clone trang `/tin-tuc` của locdaunam.com.
///
/// Vừa là tab gốc của AppShell vừa là route `/tin-tuc`, nên tự có Scaffold/AppBar
/// và không phụ thuộc vào nút quay lại.
class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  List<NewsArticle>? _articles;
  NewsPageInfo _page = const NewsPageInfo();

  /// Nhóm đang lọc; null = tất cả.
  String? _section;

  @override
  void initState() {
    super.initState();
    NewsRepository.revision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    NewsRepository.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final articles = await NewsRepository.all();
    final page = await NewsRepository.page();
    if (!mounted) return;
    setState(() {
      _articles = articles;
      _page = page;
      if (_section != null && !articles.any((a) => a.section == _section)) _section = null;
    });
  }

  Future<void> _refresh() async {
    final changed = await NewsRepository.refresh(force: true);
    if (!changed) await _load(); // có thay đổi thì `revision` đã gọi _load
  }

  /// Tên các nhóm theo thứ tự của web; nhóm lạ (bài mới từ web) đứng đầu.
  List<String> _sectionTitles(List<NewsArticle> articles) {
    final fromPage = [for (final s in _page.sections) s.title];
    final extra = <String>[];
    for (final a in articles) {
      if (a.section.isNotEmpty && !fromPage.contains(a.section) && !extra.contains(a.section)) extra.add(a.section);
    }
    return [...extra, ...fromPage.where((t) => articles.any((a) => a.section == t))];
  }

  @override
  Widget build(BuildContext context) {
    final articles = _articles;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: Navigator.canPop(context) ? null : Responsive.gutter(context),
        title: const Text('Cẩm nang'),
        actions: [
        ],
      ),
      body: articles == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              color: AppColors.primaryDark,
              onRefresh: _refresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(top: 16, bottom: 40),
                child: SafeArea(
                  top: false,
                  child: ContentFrame(child: _content(context, articles)),
                ),
              ),
            ),
    );
  }

  Widget _content(BuildContext context, List<NewsArticle> articles) {
    final titles = _sectionTitles(articles);
    final shown = _section == null ? articles : articles.where((a) => a.section == _section).toList();
    final featured = shown.isEmpty ? null : shown.first;
    final rest = shown.skip(1).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageIntro(eyebrow: _page.eyebrow, title: _page.title, description: _page.description),
        const SizedBox(height: 22),
        if (_page.coverTitle.isNotEmpty) ...[_JournalCover(_page), const SizedBox(height: 22)],
        if (titles.length > 1) ...[
          _SectionChips(titles: titles, selected: _section, onSelect: (s) => setState(() => _section = s)),
          const SizedBox(height: 22),
        ],
        if (articles.isEmpty)
          ErrorRetry(message: 'Chưa tải được danh sách bài viết.', onRetry: _refresh)
        else ...[
          if (featured != null) NewsFeaturedCard(featured),
          // Xem tất cả: giữ nguyên các nhóm như trên web. Đang lọc: một lưới duy nhất.
          if (_section == null)
            for (final t in titles) ..._sectionBlock(context, t, rest.where((a) => a.section == t).toList())
          else
            ..._sectionBlock(context, _section!, rest),
          // Bài chưa thuộc nhóm nào (web chưa xếp) vẫn phải hiện.
          if (_section == null && rest.any((a) => !titles.contains(a.section))) ...[
            const SizedBox(height: 28),
            _grid(rest.where((a) => !titles.contains(a.section)).toList()),
          ],
        ],
        if (_page.links.isNotEmpty) ...[const SizedBox(height: 32), _LinksAside(_page)],
      ],
    );
  }

  List<Widget> _sectionBlock(BuildContext context, String title, List<NewsArticle> items) {
    final section = _page.sections.where((s) => s.title == title).firstOrNull;
    final hasFeature = section?.featureTitle != null && !isHiddenHref(section!.featureHref ?? '');
    if (items.isEmpty && !hasFeature) return const [];
    return [
      const SizedBox(height: 32),
      SectionHeader(title: title),
      if (hasFeature) ...[const SizedBox(height: 14), _FeatureLink(section)],
      if (items.isNotEmpty) ...[const SizedBox(height: 14), _grid(items)],
    ];
  }

  Widget _grid(List<NewsArticle> items) => AdaptiveGrid(
        minTile: 300,
        maxColumns: 3,
        gap: 16,
        children: [for (final a in items) NewsCard(a)],
      );
}

/// Khối bìa "Giữ một nét xưa. Viết một mùa mới." (`.journal-cover` trên web).
class _JournalCover extends StatelessWidget {
  const _JournalCover(this.page);

  final NewsPageInfo page;

  @override
  Widget build(BuildContext context) {
    final big = Responsive.isTablet(context);
    final text = Padding(
      padding: EdgeInsets.all(big ? 30 : 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(page.coverKicker, style: AppText.eyebrow.copyWith(color: AppColors.onPrimary)),
          const SizedBox(height: 12),
          Text(page.coverTitle, style: AppText.serif(size: big ? 34 : 27, color: AppColors.onPrimary, height: 1.15)),
          const SizedBox(height: 10),
          Text(page.coverText, style: AppText.sans(size: 15, color: AppColors.onPrimary)),
        ],
      ),
    );
    final image = page.coverImage == null
        ? null
        : Image.asset(page.coverImage!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink());
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: AppColors.heroGradient),
        child: LayoutBuilder(builder: (context, c) {
          if (image == null) return text;
          if (c.maxWidth >= 640) {
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 6, child: text),
                  Expanded(flex: 5, child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 240), child: image)),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [text, AspectRatio(aspectRatio: 16 / 9, child: image)],
          );
        }),
      ),
    );
  }
}

class _SectionChips extends StatelessWidget {
  const _SectionChips({required this.titles, required this.selected, required this.onSelect});

  final List<String> titles;
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, String? value) {
      final on = selected == value;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: on,
          onSelected: (_) => onSelect(value),
          showCheckmark: false,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          labelStyle: AppText.sans(size: 13.5, weight: FontWeight.w700, color: on ? AppColors.onPrimary : AppColors.inkSoft),
          selectedColor: AppColors.primary,
          backgroundColor: AppColors.surface,
          side: BorderSide(color: on ? AppColors.primaryDeep : AppColors.line),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [chip('Tất cả', null), for (final t in titles) chip(t, t)]),
    );
  }
}

/// Thẻ nổi bật đầu nhóm dẫn sang trang khác (web: thẻ đỏ "Tết Đinh Mùi 2027 là ngày nào?").
class _FeatureLink extends StatelessWidget {
  const _FeatureLink(this.section);

  final NewsSection section;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      color: AppColors.primary,
      child: Ink(
        decoration: BoxDecoration(gradient: AppColors.heroGradient),
        child: InkWell(
          onTap: () => openWebHref(context, section.featureHref ?? ''),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(section.featureTitle ?? '', style: AppText.serif(size: 22, color: AppColors.onPrimary)),
                      if ((section.featureText ?? '').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(section.featureText!, style: AppText.sans(size: 15, color: AppColors.onPrimary)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(Icons.arrow_forward, color: AppColors.onPrimary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Khung "Tra cứu và trải nghiệm" cuối trang.
class _LinksAside extends StatelessWidget {
  const _LinksAside(this.page);

  final NewsPageInfo page;

  @override
  Widget build(BuildContext context) {
    final links = page.links.where((l) => !isHiddenHref(l.href)).toList();
    if (links.isEmpty) return const SizedBox.shrink();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(page.linksTitle, style: AppText.h3),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final l in links)
                TextButton(
                  onPressed: () => openWebHref(context, l.href),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryDark,
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(l.text,
                      style: AppText.sans(size: 15, weight: FontWeight.w700, color: AppColors.primaryDark)
                          .copyWith(decoration: TextDecoration.underline)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
