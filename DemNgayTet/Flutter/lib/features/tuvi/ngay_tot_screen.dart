// Màn "Ngày tốt" — clone mục #calendar của tuvi-ai-three.vercel.app.
// Nguồn: home.html (#calendar), utilities-ui.js (loadCalendar/renderCalendar/renderMonth/
// renderPersonal), calendar-book.js, calendar-personal.js. Dữ liệu ngày lấy qua
// [AlmanacSource.instance] — mặc định tính trên máy (assets/tuvi/almanac_engine.js).
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'almanac/almanac_engine.dart';
import 'almanac/almanac_source.dart';
import 'almanac/data/birth_store.dart';
import 'almanac/logic/calendar_book.dart';
import 'almanac/logic/calendar_personal.dart';
import 'almanac/widgets/almanac_pages.dart';
import 'almanac/widgets/birth_sheet.dart';

class NgayTotScreen extends StatefulWidget {
  const NgayTotScreen({super.key});

  @override
  State<NgayTotScreen> createState() => _NgayTotScreenState();
}

class _NgayTotScreenState extends State<NgayTotScreen> {
  final _source = AlmanacSource.instance;
  final _birthStore = AlmanacBirthStore();

  Map<String, dynamic>? _calendar;
  String _selected = vietnamToday();
  String _purpose = 'general';
  String _message = '';
  bool _busy = false;
  int _request = 0;
  int _direction = 1;
  AlmanacBirth? _birth;
  NatalPillars? _natal;

  @override
  void initState() {
    super.initState();
    _load(_selected);
    _restoreBirth();
  }

  Future<void> _restoreBirth() async {
    final b = await _birthStore.load();
    if (b != null) await _applyBirth(b, save: false);
  }

  Future<void> _applyBirth(AlmanacBirth? b, {bool save = true}) async {
    if (save) await _birthStore.save(b);
    if (b == null) {
      if (mounted) {
        setState(() {
          _birth = null;
          _natal = null;
        });
      }
      return;
    }
    final src = _source;
    if (src is! LocalAlmanacSource) return; // tứ trụ cần bộ tính trên máy
    try {
      final p = await src.pillars(b.year, b.month, b.day, b.hour, b.minute);
      if (!mounted) return;
      setState(() {
        _birth = b;
        _natal = NatalPillars(
          pillars: {for (final e in p.entries) e.key: (e.value as Map).cast<String, dynamic>()},
          checksum: [for (final k in const ['year', 'month', 'day', 'hour']) (p[k] as Map)['ganZhi']].join(' '),
        );
      });
    } catch (e) {
      if (mounted) setState(() => _message = '$e');
    }
  }

  Future<void> _load(String date) async {
    try {
      calendarDateParts(date);
    } on FormatException catch (e) {
      setState(() => _message = e.message);
      return;
    }
    final n = ++_request;
    final previous = (_calendar?['day'] as Map?)?['date'] as String?;
    setState(() {
      _direction = previous == null || date.compareTo(previous) >= 0 ? 1 : -1;
      _selected = date;
      _busy = true;
      _message = 'Đang tra ngày ${displayDate(date)}…';
    });
    try {
      final data = await _source.forDate(isoToDate(date));
      if (n != _request || !mounted) return;
      if ((data['day'] as Map?)?['date'] != date) throw const AlmanacException('Ngày nhận được không khớp. Vui lòng tra lại.');
      setState(() {
        _calendar = data;
        _message = '';
      });
    } catch (e) {
      if (n != _request || !mounted) return;
      final cur = (_calendar?['day'] as Map?)?['date'] as String?;
      setState(() => _message = 'Chưa tra được ngày ${displayDate(date)}: $e'
          '${cur != null ? ' Trang lịch bên dưới vẫn là ngày ${displayDate(cur)}. Bấm Tra lại để thử tiếp.' : ' Bấm Tra lại để thử tiếp.'}');
    } finally {
      if (n == _request && mounted) setState(() => _busy = false);
    }
  }

  void _move(int delta, {bool month = false}) {
    final next = shiftCalendarDate(_selected, delta, month: month);
    if (next != null) _load(next);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isoToDate(_selected),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      locale: const Locale('vi'),
      helpText: 'Chọn ngày',
    );
    if (picked != null) _load(isoDate(picked));
  }

  Future<void> _setupBirth() async {
    final b = await showBirthSheet(context, _birth);
    if (b != null) await _applyBirth(b);
  }

  @override
  Widget build(BuildContext context) {
    final wide = Responsive.isWide(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ngày tốt')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 16, bottom: 40),
          child: ContentFrame(
            maxWidth: wide ? Responsive.pageWidth : Responsive.readingWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageIntro(
                  eyebrow: 'LỊCH VIỆT · UTC+7',
                  title: 'Mỗi ngày, một trang lịch',
                  description: _natal != null ? 'Đối chiếu lá số trong phiên' : 'Lịch chung · chưa có lá số',
                ),
                const SizedBox(height: 16),
                _cover(),
                const SizedBox(height: 12),
                _toolbar(),
                if (_message.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Semantics(
                    liveRegion: true,
                    child: Text(_message, style: AppText.sans(size: 14.5, color: AppColors.inkSoft)),
                  ),
                ],
                const SizedBox(height: 16),
                if (_calendar == null)
                  _busy
                      ? Padding(
                          padding: const EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator(color: AppColors.primaryDeep)),
                        )
                      : ErrorRetry(message: 'Chưa có trang lịch để hiển thị.', onRetry: () => _load(_selected))
                else
                  _book(wide),
                const SizedBox(height: 16),
                Text('Chọn ngày, chọn việc và xem trọn thông tin trên từng trang lịch.',
                    textAlign: TextAlign.center, style: AppText.caption),
                const SizedBox(height: 10),
                Center(
                  child: GhostButton(
                    label: 'Xin xăm online',
                    icon: Icons.auto_awesome,
                    onPressed: () => Navigator.pushNamed(context, AppRoutes.xinXam),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cover() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Text('☯', style: AppText.sans(size: 26, color: AppColors.onPrimary)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('LỊCH NGÀY TỐT', style: AppText.serif(size: 18, color: AppColors.onPrimary)),
            Text('TỬ VI AI · ÂM DƯƠNG LỊCH VIỆT', style: AppText.eyebrow.copyWith(color: AppColors.onPrimary)),
          ]),
        ),
        Text(_selected.substring(0, 4), style: AppText.serif(size: 24, color: AppColors.onPrimary)),
      ]),
    );
  }

  Widget _toolbar() {
    final p = calendarDateParts(_selected);
    final date = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Chọn ngày', style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.inkSoft)),
      const SizedBox(height: 4),
      GhostButton(icon: Icons.event, label: displayDate(_selected), expand: true, onPressed: _pickDate),
      const SizedBox(height: 2),
      Text('Ngày ${p.day} tháng ${p.month} năm ${p.year}', style: AppText.caption),
    ]);
    final purpose = DropdownButtonFormField<String>(
      initialValue: _purpose,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Việc bạn dự định làm'),
      items: [for (final x in purposes) DropdownMenuItem(value: x.key, child: Text(x.label))],
      onChanged: (v) => setState(() => _purpose = v ?? 'general'),
    );
    final actions = Wrap(spacing: 8, runSpacing: 8, children: [
      GhostButton(label: 'Về hôm nay', onPressed: () => _load(vietnamToday())),
      Semantics(
        label: 'Tra lại ngày đang chọn',
        child: GhostButton(label: '↻ Tra lại', onPressed: () => _load(_selected)),
      ),
    ]);
    return AppCard(
      child: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth >= 640) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: date),
            const SizedBox(width: 12),
            Expanded(child: purpose),
            const SizedBox(width: 12),
            actions,
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          date,
          const SizedBox(height: 12),
          purpose,
          const SizedBox(height: 12),
          actions,
        ]);
      }),
    );
  }

  Widget _book(bool wide) {
    final cal = _calendar!;
    final day = (cal['day'] as Map).cast<String, dynamic>();
    final days = [for (final d in cal['days'] as List) (d as Map).cast<String, dynamic>()];
    final verdict = purposeVerdict(day, _purpose, _natal);
    final reduce = MediaQuery.of(context).disableAnimations;

    final face = AnimatedSwitcher(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 780),
      switchInCurve: const Cubic(.22, .6, .25, 1),
      transitionBuilder: (child, anim) {
        // Lật trang: trang cũ xoay quanh mép (tiến → mép phải, lùi → mép trái), như createCalendarTurn.
        final isOld = child.key != ValueKey(day['date']);
        return AnimatedBuilder(
          animation: anim,
          child: child,
          builder: (context, child) {
            final t = isOld ? 1 - anim.value : 0.0;
            final angle = _direction * t * 105 * math.pi / 180;
            return Opacity(
              opacity: isOld ? (1 - t).clamp(0.0, 1.0) : anim.value,
              child: Transform(
                alignment: _direction > 0 ? Alignment.centerRight : Alignment.centerLeft,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 1 / 1600)
                  ..rotateY(angle),
                child: child,
              ),
            );
          },
        );
      },
      child: KeyedSubtree(key: ValueKey(day['date']), child: AlmanacDateFace(day: day)),
    );

    final flip = Row(children: [
      Expanded(
        child: GhostButton(
          label: '← Ngày trước',
          onPressed: _selected == calendarMin ? null : () => _move(-1),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text('Lật một trang\nđón một ngày', textAlign: TextAlign.center, style: AppText.caption),
      ),
      Expanded(
        child: GhostButton(
          label: 'Ngày sau →',
          onPressed: _selected == calendarMax ? null : () => _move(1),
        ),
      ),
    ]);

    final left = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      face,
      const SizedBox(height: 12),
      flip,
      const SizedBox(height: 14),
      AlmanacMonth(
        selected: day['date'] as String,
        days: days,
        purpose: _purpose,
        natal: _natal,
        onPick: _load,
        onMonth: (d) => _move(d, month: true),
      ),
    ]);
    final right = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AlmanacDayDetails(day: day, verdict: verdict),
      const SizedBox(height: 14),
      AlmanacPersonal(
        day: day,
        personal: verdict.personal,
        onSetup: _setupBirth,
        onClear: _birth == null ? null : () => _applyBirth(null),
      ),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('TỬ VI AI', style: AppText.caption),
        Text('Lịch Việt · Giờ Việt Nam UTC+7', style: AppText.caption),
      ]),
    ]);

    final body = wide || Responsive.isTablet(context) && MediaQuery.orientationOf(context) == Orientation.landscape
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: left),
            const SizedBox(width: 20),
            Expanded(flex: 6, child: right),
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, const SizedBox(height: 16), right]);
    return AnimatedOpacity(
      opacity: _busy ? .6 : 1,
      duration: const Duration(milliseconds: 150),
      child: body,
    );
  }
}
