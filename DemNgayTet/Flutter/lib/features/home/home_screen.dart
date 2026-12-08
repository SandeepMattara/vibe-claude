import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_shell.dart';
import '../../app/routes.dart';
import '../../core/layout/responsive.dart';
import '../../core/lunar/lunar_core.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import '../news/data/news_repository.dart';
import 'home_catalog.dart';
import 'widgets/experience_card.dart';

/// Trang chủ — clone bố cục trang chủ locdaunam.com:
/// hero đếm ngược → 6 trải nghiệm → lối tắt → cẩm nang → chân trang.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            titleSpacing: Responsive.gutter(context),
            title: const _Brand(),
          ),
          const SliverToBoxAdapter(child: _CountdownHero()),
          SliverToBoxAdapter(
            child: ContentFrame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 36),
                  const Eyebrow('Mang Tết đến gần hơn'),
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'Một chút Tết, '),
                      TextSpan(
                        text: 'theo cách của bạn.',
                        style: AppText.sans(
                          size: Responsive.isTablet(context) ? 30 : 24,
                          weight: FontWeight.w500,
                          color: AppColors.primaryDark,
                        ).copyWith(fontStyle: FontStyle.italic),
                      ),
                    ]),
                    style: AppText.serif(size: Responsive.isTablet(context) ? 34 : 27),
                  ),
                  const SizedBox(height: 10),
                  Text('Chọn một trải nghiệm.\nGiữ lại một khoảnh khắc.', style: AppText.body),
                  const SizedBox(height: 20),
                  AdaptiveGrid(
                    minTile: 320,
                    maxColumns: 3,
                    children: [
                      for (final e in HomeCatalog.featured) ExperienceCard(e),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const _QuickLinks(),
                  const SizedBox(height: 36),
                  const _TuViBanner(),
                  const SizedBox(height: 40),
                  const _Guides(),
                  const SizedBox(height: 32),
                  const _Footer(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // iPad đã có logo trên navigation rail.
        if (!Responsive.isTablet(context)) ...[
          Image.asset('assets/common/logo.png', width: 38, height: 38),
          const SizedBox(width: 10),
        ],
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Lộc Đầu Năm', style: AppText.serif(size: 19, height: 1.1)),
            Text('TẾT VIỆT ONLINE', style: AppText.eyebrow.copyWith(fontSize: 9.5, letterSpacing: 2)),
          ],
        ),
      ],
    );
  }
}

/// Hero đếm ngược tới 00:00 mùng 1 Tết (giờ Việt Nam).
///
/// Web cố định Tết 2027; ở đây tính Tết kế tiếp bằng [LunarCore] nên qua Tết
/// app tự chuyển sang đếm năm sau.
class _CountdownHero extends StatefulWidget {
  const _CountdownHero();

  @override
  State<_CountdownHero> createState() => _CountdownHeroState();
}

class _CountdownHeroState extends State<_CountdownHero> {
  static const _weekdays = ['THỨ HAI', 'THỨ BA', 'THỨ TƯ', 'THỨ NĂM', 'THỨ SÁU', 'THỨ BẢY', 'CHỦ NHẬT'];

  late Timer _timer;
  late DateTime _now;
  late DateTime _tet;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(_tick));
  }

  void _tick() {
    _now = LunarCore.nowVn();
    _tet = LunarCore.nextTet(_now);
  }

  /// Số thứ Hai sau hôm nay và trước mùng 1 Tết.
  int _mondaysToTet() {
    var d = DateTime(_now.year, _now.month, _now.day + 1);
    final tet = DateTime(_tet.year, _tet.month, _tet.day);
    var n = 0;
    while (d.isBefore(tet)) {
      if (d.weekday == DateTime.monday) n++;
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return n;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = _tet.difference(_now);
    final canChi = LunarCore.yearCanChi(_tet.year);
    final wide = Responsive.isTablet(context);
    // Ba ngày Tết: thay bộ đếm bằng lời chúc.
    final lunarToday = LunarCore.fromSolar(_now);
    final isTetDay = lunarToday.month == 1 && !lunarToday.leap && lunarToday.day <= 3;

    final heading = Column(
      crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Eyebrow('Tết Việt · Xuân $canChi', color: AppColors.onHero, showRule: true),
        const SizedBox(height: 14),
        Text(
          isTetDay ? 'Chúc mừng năm mới.' : 'Đếm ngược Tết.',
          textAlign: wide ? TextAlign.start : TextAlign.center,
          style: AppText.serif(size: wide ? 52 : 38, color: AppColors.onHero, height: 1.05),
        ),
        Text(
          'Chạm ngõ mùa xuân.',
          textAlign: wide ? TextAlign.start : TextAlign.center,
          style: AppText.sans(size: wide ? 40 : 30, weight: FontWeight.w500, color: Colors.white, height: 1.15)
              .copyWith(fontStyle: FontStyle.italic, shadows: const [
            Shadow(color: Color(0x55704000), blurRadius: 6, offset: Offset(0, 1)),
          ]),
        ),
        const SizedBox(height: 12),
        Text(
          'Chờ một chuyến về nhà. Một bữa cơm đông đủ.\nVà những điều tốt đẹp đang bắt đầu.',
          textAlign: wide ? TextAlign.start : TextAlign.center,
          style: AppText.sans(size: wide ? 16 : 14.5, color: AppColors.onHero.withValues(alpha: .82)),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${_tet.day}'),
                TextSpan(
                  text: '/${_tet.month}',
                  style: AppText.serif(size: 22, weight: FontWeight.w500, color: AppColors.onHero),
                ),
              ]),
              style: AppText.serif(size: 36, color: AppColors.onHero, height: 1),
            ),
            Container(
              width: 1,
              height: 34,
              margin: const EdgeInsets.symmetric(horizontal: 14),
              color: AppColors.onHero.withValues(alpha: .35),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_weekdays[_tet.weekday - 1]} · ${_tet.year}',
                    style: AppText.eyebrow.copyWith(color: AppColors.onHero, fontSize: 10.5)),
                const SizedBox(height: 2),
                Text('Mùng 1 Tết $canChi',
                    style: AppText.sans(size: 15, weight: FontWeight.w700, color: AppColors.onHero)),
              ],
            ),
          ],
        ),
      ],
    );

    final calendar = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _BlocCalendar(days: left.inDays, celebrate: isTetDay),
        if (!isTetDay) ...[
          const SizedBox(height: 14),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${_mondaysToTet()}', style: const TextStyle(fontWeight: FontWeight.w800)),
              const TextSpan(text: ' cái thứ Hai nữa là tới Tết'),
            ]),
            textAlign: TextAlign.center,
            style: AppText.sans(size: 17, weight: FontWeight.w700, color: AppColors.onHero),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _TimeBox(left.inDays, 'Ngày'),
            const SizedBox(width: 6),
            _TimeBox(left.inHours % 24, 'Giờ'),
            const SizedBox(width: 6),
            _TimeBox(left.inMinutes % 60, 'Phút'),
            const SizedBox(width: 6),
            _TimeBox(left.inSeconds % 60, 'Giây'),
          ],
        ),
        const SizedBox(height: 12),
        Text('Mỗi giây gần hơn một mùa sum vầy.',
            style: AppText.sans(size: 13.5, color: AppColors.onHero.withValues(alpha: .8))),
      ],
    );

    final buttons = Wrap(
      spacing: 12,
      runSpacing: 10,
      alignment: wide ? WrapAlignment.start : WrapAlignment.center,
      children: [
        FilledButton(
          onPressed: () => Navigator.pushNamed(context, AppRoutes.tet2027),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.isDark ? AppColors.primary : AppColors.onHero,
            foregroundColor: AppColors.isDark ? Colors.white : AppColors.primaryBright,
            minimumSize: const Size(0, 50),
            padding: const EdgeInsets.symmetric(horizontal: 22),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            textStyle: AppText.sans(size: 15, weight: FontWeight.w700),
          ),
          child: Text('Khám phá Tết ${_tet.year}'),
        ),
        OutlinedButton(
          onPressed: () => AppShell.goTo(context, AppShell.tabCalendar),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.onHero,
            side: BorderSide(color: AppColors.onHero.withValues(alpha: .55)),
            minimumSize: const Size(0, 50),
            padding: const EdgeInsets.symmetric(horizontal: 22),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            textStyle: AppText.sans(size: 15, weight: FontWeight.w700),
          ),
          child: const Text('Tra lịch âm'),
        ),
      ],
    );

    return Semantics(
      label: 'Còn ${left.inDays} ngày đến Tết Nguyên đán ${_tet.year}, '
          'lúc 00:00 ngày ${_tet.day}/${_tet.month} theo giờ Việt Nam.',
      child: Container(
        decoration: BoxDecoration(gradient: AppColors.heroGradient),
        child: Stack(
          children: [
            // Số năm chìm ở góc, như trên web.
            Positioned(
              left: -8,
              bottom: -28,
              child: ExcludeSemantics(
                child: Text('${_tet.year}',
                    style: AppText.serif(size: wide ? 180 : 120, color: Colors.white.withValues(alpha: .13), height: 1)),
              ),
            ),
            ContentFrame(
              padding: EdgeInsets.fromLTRB(
                  Responsive.gutter(context), wide ? 48 : 30, Responsive.gutter(context), wide ? 52 : 34),
              child: wide
                  ? Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [heading, const SizedBox(height: 26), buttons],
                          ),
                        ),
                        const SizedBox(width: 32),
                        Expanded(flex: 5, child: Center(child: calendar)),
                      ],
                    )
                  : Column(
                      children: [heading, const SizedBox(height: 22), calendar, const SizedBox(height: 22), buttons],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tờ lịch bloc với số ngày còn lại in đè lên ảnh nền (ảnh gốc của web để trống giữa).
class _BlocCalendar extends StatelessWidget {
  const _BlocCalendar({required this.days, required this.celebrate});

  final int days;
  final bool celebrate;

  @override
  Widget build(BuildContext context) {
    final width = Responsive.value(context, phone: 250.0, tablet: 300.0, wide: 340.0);
    return SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: 840 / 1194,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/home/lich_bloc_2027.webp', fit: BoxFit.contain),
            // Vùng trống giữa "CÒN" và "NGÀY NỮA LÀ" nằm ở khoảng 43%–66% chiều cao ảnh.
            Align(
              alignment: const Alignment(0, .1),
              child: FractionallySizedBox(
                widthFactor: .5,
                heightFactor: .22,
                child: FittedBox(
                  child: Text(
                    celebrate ? '0' : '$days',
                    style: AppText.serif(size: 96, weight: FontWeight.w900, color: const Color(0xFF8B1D1D), height: 1),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox(this.value, this.label);

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.isDark ? AppColors.surface : AppColors.onHero.withValues(alpha: .9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.isDark ? AppColors.lineStrong : Colors.white.withValues(alpha: .35)),
      ),
      child: Column(
        children: [
          Text(
            value.toString().padLeft(2, '0'),
            style: AppText.sans(size: 26, weight: FontWeight.w700, color: AppColors.isDark ? Colors.white : AppColors.primaryBright, height: 1.1)
                .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          Text(label, style: AppText.sans(size: 12, color: Colors.white.withValues(alpha: .85))),
        ],
      ),
    );
  }
}

/// Lối tắt dạng chữ dưới lưới thẻ (như web): lịch 2027, tử vi 2026.
class _QuickLinks extends StatelessWidget {
  const _QuickLinks();

  @override
  Widget build(BuildContext context) {
    Widget link(String label, String route, [Object? args]) => ActionChip(
          label: Text(label),
          onPressed: () => Navigator.pushNamed(context, route, arguments: args),
          backgroundColor: AppColors.surface,
          side: BorderSide(color: AppColors.line),
          shape: const StadiumBorder(),
          labelStyle: AppText.sans(size: 13.5, weight: FontWeight.w600, color: AppColors.primaryDark),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        );
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        link('Lịch âm dương 2027', AppRoutes.vanNien, 2027),
        link('Tử vi Bính Ngọ 2026', AppRoutes.tuVi2026),
      ],
    );
  }
}

/// Dải giới thiệu mục Tử Vi Đẩu Số (website thứ hai được gộp vào app).
class _TuViBanner extends StatelessWidget {
  const _TuViBanner();

  @override
  Widget build(BuildContext context) {
    final wide = Responsive.isTablet(context);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('Tử Vi Đẩu Số · Bát Tự · Cổ học phương Đông'),
        const SizedBox(height: 8),
        Text('Lập lá số Tử Vi & Bát Tự', style: AppText.serif(size: wide ? 28 : 23)),
        const SizedBox(height: 8),
        Text(
          'Nhập thông tin sinh để tạo lá số 12 cung và phân tích Bát Tự (Tứ Trụ) chi tiết, dễ hiểu.',
          style: AppText.body,
        ),
      ],
    );
    final actions = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        PrimaryButton(
          label: 'Lập lá số ngay',
          icon: Icons.auto_awesome,
          onPressed: () => AppShell.goTo(context, AppShell.tabTuVi),
        ),
        GhostButton(label: 'Xin xăm', onPressed: () => Navigator.pushNamed(context, AppRoutes.xinXam)),
        GhostButton(label: 'Ngày tốt', onPressed: () => Navigator.pushNamed(context, AppRoutes.ngayTot)),
      ],
    );
    return AppCard(
      color: AppColors.surfaceWarm,
      borderColor: AppColors.lineStrong,
      padding: EdgeInsets.all(wide ? 28 : 20),
      child: wide
          ? Row(children: [Expanded(child: text), const SizedBox(width: 24), Flexible(child: actions)])
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [text, const SizedBox(height: 16), actions],
            ),
    );
  }
}

/// "Cẩm nang đón Tết" — vài bài mới nhất từ mục Tin tức.
class _Guides extends StatefulWidget {
  const _Guides();

  @override
  State<_Guides> createState() => _GuidesState();
}

class _GuidesState extends State<_Guides> {
  late final Future<List<NewsArticle>> _articles = NewsRepository.all();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          eyebrow: 'Những câu chuyện mùa xuân',
          title: 'Cẩm nang đón Tết.',
          action: TextButton(
            onPressed: () => AppShell.goTo(context, AppShell.tabNews),
            style: TextButton.styleFrom(foregroundColor: AppColors.primaryDark),
            child: Text('Xem cẩm nang', style: AppText.sans(size: 14, weight: FontWeight.w700, color: AppColors.primaryDark)),
          ),
        ),
        const SizedBox(height: 14),
        FutureBuilder<List<NewsArticle>>(
          future: _articles,
          builder: (context, snap) {
            final items = (snap.data ?? const <NewsArticle>[]).take(Responsive.isWide(context) ? 3 : 2).toList();
            if (items.isEmpty) return const SizedBox.shrink();
            return AdaptiveGrid(
              minTile: 320,
              maxColumns: 3,
              children: [
                for (final a in items)
                  AppCard(
                    onTap: () => Navigator.pushNamed(context, AppRoutes.newsDetail, arguments: a.slug),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Eyebrow(a.category),
                        const SizedBox(height: 8),
                        Text(a.title, style: AppText.serif(size: 18, height: 1.25)),
                        const SizedBox(height: 8),
                        Text(a.excerpt,
                            maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(fontSize: 14)),
                        const SizedBox(height: 12),
                        Text('Đọc bài viết →',
                            style: AppText.sans(size: 13.5, weight: FontWeight.w700, color: AppColors.primaryDark)),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DisclaimerNote(
          'Lịch âm dương được tính theo giờ Việt Nam. Lời luận Tarot, tử vi và quẻ dùng cho giải trí và suy ngẫm.',
        ),
        const SizedBox(height: 20),
        Text('Gìn giữ nếp xưa, khai mở tương lai.',
            textAlign: TextAlign.center,
            style: AppText.sans(size: 14, color: AppColors.inkSoft).copyWith(fontStyle: FontStyle.italic)),
      ],
    );
  }
}
