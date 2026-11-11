import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/calendar_content.dart';
import 'widgets/rich_segments.dart';

/// Màn "Tết 2027" (web: /tet-2027). Toàn bộ chữ lấy từ
/// `assets/calendar/tet_2027.json` (trích bởi `crawler/calendar_extract.py`).
class Tet2027Screen extends StatefulWidget {
  const Tet2027Screen({super.key});

  @override
  State<Tet2027Screen> createState() => _Tet2027ScreenState();
}

class _Tet2027ScreenState extends State<Tet2027Screen> {
  late final Future<Map<String, dynamic>> _data = CalendarContent.loadTet2027();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snap) {
        final d = snap.data;
        if (d == null) {
          return AppPage(
            title: 'Tết 2027',
            children: [
              if (snap.hasError)
                const ErrorRetry(message: 'Chưa tải được nội dung. Vui lòng mở lại trang.')
              else
                Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator(color: AppColors.primaryDeep)),
                ),
            ],
          );
        }
        return AppPage(
          title: d['breadcrumb'] as String,
          children: [
            _hero(context, d),
            const SizedBox(height: 16),
            _dates(d['dates'] as Map<String, dynamic>),
            const SizedBox(height: 16),
            _notice(context, d['holidayNotice'] as Map<String, dynamic>),
            const SizedBox(height: 16),
            _cards(context, d['cards'] as Map<String, dynamic>),
            const SizedBox(height: 16),
            _faq(d['faq'] as Map<String, dynamic>),
            const SizedBox(height: 16),
            AppCard(
              color: AppColors.surfaceWarm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, p) in Seg.paragraphs(d['footer']).indexed) ...[
                    if (i > 0) const SizedBox(height: 8),
                    RichSegments(p, style: AppText.caption.copyWith(color: AppColors.inkSoft)),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _hero(BuildContext context, Map<String, dynamic> d) {
    final cta = d['cta'] as Map<String, dynamic>;
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(d['eyebrow'] as String),
        const SizedBox(height: 10),
        Text(d['title'] as String, style: AppText.serif(size: Responsive.isTablet(context) ? 40 : 30, height: 1.15)),
        const SizedBox(height: 12),
        RichSegments(Seg.list(d['lead']), style: AppText.body.copyWith(fontSize: 16.5)),
        const SizedBox(height: 10),
        Text(d['note'] as String, style: AppText.body),
        const SizedBox(height: 16),
        PrimaryButton(
          label: cta['label'] as String,
          icon: Icons.calendar_month,
          onPressed: () => openHref(context, cta['href'] as String),
        ),
      ],
    );
    final countdown = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 330),
        child: _Countdown(d['countdown'] as Map<String, dynamic>),
      ),
    );
    return AppCard(
      padding: EdgeInsets.all(Responsive.isTablet(context) ? 32 : 20),
      radius: 24,
      child: LayoutBuilder(builder: (context, c) {
        // Web: md:grid-cols-[1.2fr_1fr].
        if (c.maxWidth >= 640) {
          return Row(
            children: [
              Expanded(flex: 6, child: copy),
              const SizedBox(width: 32),
              Expanded(flex: 5, child: countdown),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [copy, const SizedBox(height: 24), countdown],
        );
      }),
    );
  }

  Widget _dates(Map<String, dynamic> t) {
    final cols = (t['columns'] as List).cast<String>();
    final rows = (t['rows'] as List).cast<Map<String, dynamic>>();
    TableRow row(List<String> cells, {bool head = false}) => TableRow(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
          children: [
            for (final (i, c) in cells.indexed)
              Padding(
                padding: EdgeInsets.only(top: 12, bottom: 12, right: i < 2 ? 10 : 0),
                child: Text(
                  c,
                  style: head || i == 0 ? AppText.bodyStrong : AppText.sans(color: AppColors.inkSoft),
                ),
              ),
          ],
        );
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t['title'] as String, style: AppText.h2),
          const SizedBox(height: 8),
          Semantics(
            label: t['caption'] as String,
            child: Table(
              columnWidths: const {0: FlexColumnWidth(1.25), 1: FlexColumnWidth(1.1), 2: FlexColumnWidth(1)},
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                row(cols, head: true),
                for (final r in rows) row([r['name'] as String, r['lunar'] as String, r['solarLabel'] as String]),
              ],
            ),
          ),
          for (final p in Seg.paragraphs(t['note'])) ...[const SizedBox(height: 14), RichSegments(p)],
        ],
      ),
    );
  }

  Widget _notice(BuildContext context, Map<String, dynamic> s) {
    final link = s['link'] as Map<String, dynamic>;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['title'] as String, style: AppText.h2),
          for (final p in Seg.paragraphs(s['paragraphs'])) ...[const SizedBox(height: 12), RichSegments(p)],
          const SizedBox(height: 12),
          RichSegments([Seg(link['label'] as String, href: link['href'] as String)]),
        ],
      ),
    );
  }

  Widget _cards(BuildContext context, Map<String, dynamic> s) {
    final items = (s['items'] as List).cast<Map<String, dynamic>>();
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['title'] as String, style: AppText.h2),
          const SizedBox(height: 14),
          AdaptiveGrid(
            minTile: 260,
            maxColumns: 2,
            children: [
              for (final it in items)
                AppCard(
                  radius: 14,
                  onTap: () => openHref(context, it['href'] as String),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(it['title'] as String, style: AppText.sans(size: 17, weight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(it['description'] as String, style: AppText.body),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _faq(Map<String, dynamic> s) {
    final items = (s['items'] as List).cast<Map<String, dynamic>>();
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['title'] as String, style: AppText.h2),
          for (final it in items) ...[
            const SizedBox(height: 16),
            Text(it['q'] as String, style: AppText.sans(size: 17, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(it['a'] as String, style: AppText.body),
          ],
        ],
      ),
    );
  }
}

/// Tấm lịch đếm ngược — port component `spring-countdown` (chunk `1-m6vmq0urkhg.js`,
/// module 18038): số ngày in trên tấm lịch, bên dưới là giờ/phút/giây còn lẻ.
class _Countdown extends StatefulWidget {
  const _Countdown(this.config);

  final Map<String, dynamic> config;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> with WidgetsBindingObserver {
  late final DateTime _target = DateTime.parse(widget.config['target'] as String);
  Timer? _timer;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  void _tick() {
    final diff = _target.difference(DateTime.now());
    setState(() => _left = diff.isNegative ? Duration.zero : diff);
    if (_left == Duration.zero) _timer?.cancel();
  }

  void _start() {
    _timer?.cancel();
    _tick();
    if (_left > Duration.zero) _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  // Giống web: dừng đồng hồ khi trang bị ẩn, chạy lại khi quay về.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.config;
    final labels = c['labels'] as Map<String, dynamic>;
    final done = _left == Duration.zero;
    final units = [
      (labels['hours'] as String, _left.inHours % 24),
      (labels['minutes'] as String, _left.inMinutes % 60),
      (labels['seconds'] as String, _left.inSeconds % 60),
    ];
    return Semantics(
      label: done
          ? 'Chúc mừng năm mới Đinh Mùi 2027!'
          : 'Còn ${_left.inDays} ngày đến Tết Nguyên đán 2027, lúc 00:00 ngày 06/02 theo giờ Việt Nam.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 840 / 1194,
            child: LayoutBuilder(builder: (context, box) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset('assets/calendar/lich-bloc-2027.webp', fit: BoxFit.contain, semanticLabel: c['imageAlt'] as String),
                  // CSS gốc: top 44%, cao 20%, cỡ chữ clamp(50px, 27cqw, 100px).
                  Positioned(
                    left: 0,
                    right: 0,
                    top: box.maxHeight * .44,
                    height: box.maxHeight * .20,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${_left.inDays}',
                          style: AppText.serif(
                            size: (box.maxWidth * .27).clamp(50.0, 100.0),
                            weight: FontWeight.w800,
                            color: AppColors.tetRed,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
          const SizedBox(height: 9),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (i, u) in units.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Container(
                  constraints: const BoxConstraints(minWidth: 74),
                  padding: const EdgeInsets.fromLTRB(16, 11, 16, 9),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWarm,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: AppColors.lineStrong),
                  ),
                  child: Column(
                    children: [
                      Text(
                        u.$2.toString().padLeft(2, '0'),
                        style: AppText.sans(size: 27, weight: FontWeight.w700, color: AppColors.primaryDark, height: 1.1)
                            .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                      const SizedBox(height: 5),
                      Text(u.$1, style: AppText.sans(size: 12, weight: FontWeight.w600, color: AppColors.inkSoft)),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 15),
          Text(
            (done ? c['noteDone'] : c['note']) as String,
            textAlign: TextAlign.center,
            style: AppText.caption,
          ),
        ],
      ),
    );
  }
}
