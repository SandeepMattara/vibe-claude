import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/lunar/lunar_core.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../calendar/logic/daily_reading.dart';
import '../calendar/logic/viet_calendar.dart';
import '../holidays/logic/vn_holidays.dart';
import 'logic/bloc_day.dart';

/// Lịch bloc: mỗi ngày một tờ, toàn màn hình, không cuộn. Vuốt lên để xé tờ hiện tại (sang
/// ngày sau), vuốt xuống để dán lại tờ hôm trước. Màn hình luôn sáng khi đang mở.
class BlocScreen extends StatefulWidget {
  const BlocScreen({super.key});

  @override
  State<BlocScreen> createState() => _BlocScreenState();
}

class _BlocData {
  const _BlocData(this.rules, this.holidays, this.proverbs);
  final DailyRules rules;
  final List<VnHoliday> holidays;
  final List<String> proverbs;
}

class _BlocScreenState extends State<BlocScreen> with SingleTickerProviderStateMixin {
  static Future<_BlocData>? _load;

  late final DateTime _today = _vnToday();
  late DateTime _date = _today;

  /// > 0: tờ hiện tại đang bị xé lên (0..1). < 0: tờ hôm trước đang dán xuống (-1..0).
  double _progress = 0;
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 320))
    ..addListener(() => setState(() => _progress = _anim.value));

  static DateTime _vnToday() {
    final n = LunarCore.nowVn();
    return DateTime(n.year, n.month, n.day);
  }

  static Future<_BlocData> _read() async {
    Future<Map<String, dynamic>> json(String p) async => jsonDecode(await rootBundle.loadString(p)) as Map<String, dynamic>;
    final rules = await json('assets/calendar/daily_rules.json');
    final holidays = await json('assets/holidays/vn_holidays.json');
    final proverbs = await json('assets/bloc/proverbs.json');
    return _BlocData(
      DailyRules(rules),
      [for (final h in holidays['items'] as List) VnHoliday.fromJson(h as Map<String, dynamic>)],
      [for (final p in proverbs['items'] as List) p as String],
    );
  }

  @override
  void initState() {
    super.initState();
    // Toàn màn hình: ẩn thanh trạng thái + điều hướng (vuốt mép để hiện tạm).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _anim.dispose();
    super.dispose();
  }

  DateTime _shift(int days) => DateTime(_date.year, _date.month, _date.day + days);
  bool _canGo(int days) => VietCalendar.inRange(_shift(days).year);

  // ---- Kéo xé / dán ----

  void _onDragUpdate(DragUpdateDetails d, double height) {
    if (_anim.isAnimating) return;
    final p = (_progress - d.delta.dy / height).clamp(-1.0, 1.0);
    if (p > 0 && !_canGo(1) || p < 0 && !_canGo(-1)) return;
    setState(() => _progress = p);
  }

  Future<void> _onDragEnd(DragEndDetails d) async {
    if (_anim.isAnimating) return;
    final v = d.primaryVelocity ?? 0; // âm = vuốt lên
    final up = _progress > 0;
    final done = _progress.abs() > 0.28 || (up ? v < -700 : v > 700) && _progress != 0;
    _anim.value = _progress;
    if (!done) {
      await _anim.animateTo(0, curve: Curves.easeOutBack);
      return;
    }
    await _anim.animateTo(up ? 1 : -1, curve: Curves.easeIn);
    HapticFeedback.lightImpact();
    setState(() {
      _date = _shift(up ? 1 : -1);
      _progress = 0;
    });
    _anim.value = 0;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(VietCalendar.minYear, 1, 1),
      lastDate: DateTime(VietCalendar.maxYear, 12, 31),
      helpText: 'Xem tờ lịch ngày',
    );
    if (picked != null) setState(() => _date = DateTime(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgAlt,
      body: FutureBuilder<_BlocData>(
        future: _load ??= _read(),
        builder: (context, snap) {
          final data = snap.data;
          if (data == null) return Center(child: CircularProgressIndicator(color: AppColors.primaryDeep));
          BlocDay day(DateTime d) => BlocDay.of(d, rules: data.rules, holidays: data.holidays, proverbs: data.proverbs);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Column(
                children: [
                  _Binding(onClose: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragUpdate: (d) => _onDragUpdate(d, c.maxHeight),
                        onVerticalDragEnd: _onDragEnd,
                        child: _stack(c, day),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _footer(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Chồng tờ: dưới là tờ ngày sau (lộ ra khi xé), trên là tờ hiện tại; khi dán lại thì tờ
  /// hôm trước rơi từ trên xuống phủ tờ hiện tại.
  Widget _stack(BoxConstraints c, BlocDay Function(DateTime) day) {
    final h = c.maxHeight;
    final page = _BlocPage(day: day(_date), today: _today, onPickDate: _pickDate);
    if (_progress > 0) {
      final p = _progress;
      return Stack(
        children: [
          _BlocPage(day: day(_shift(1)), today: _today, onPickDate: _pickDate),
          // Xé: tờ nhấc lên từ gáy, xoay quanh góc trên trái rồi bay khỏi màn hình.
          Transform(
            alignment: Alignment.topLeft,
            transform: Matrix4.identity()
              ..translateByDouble(p * 30, -p * h * 1.1, 0, 1)
              ..rotateZ(-p * 0.35),
            child: Opacity(opacity: (1 - p * 0.6).clamp(0, 1), child: _shadowed(page, p)),
          ),
        ],
      );
    }
    if (_progress < 0) {
      final q = -_progress; // 0 = tờ hôm trước còn ở ngoài màn hình, 1 = đã dán xong
      return Stack(
        children: [
          page,
          Transform(
            alignment: Alignment.topLeft,
            transform: Matrix4.identity()
              ..translateByDouble((1 - q) * 30, -(1 - q) * h * 1.1, 0, 1)
              ..rotateZ(-(1 - q) * 0.35),
            child: _shadowed(_BlocPage(day: day(_shift(-1)), today: _today, onPickDate: _pickDate), 1 - q),
          ),
        ],
      );
    }
    return page;
  }

  Widget _shadowed(Widget child, double t) => DecoratedBox(
    decoration: BoxDecoration(
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12 + 0.2 * t), blurRadius: 10 + 20 * t, offset: Offset(0, 6 + 10 * t))],
    ),
    child: child,
  );

  Widget _footer() {
    final isToday = _date == _today;
    Widget btn(IconData icon, String label, VoidCallback? onTap) => TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryDark,
        textStyle: AppText.sans(size: 13, weight: FontWeight.w700),
        visualDensity: VisualDensity.compact,
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        btn(Icons.calendar_month_outlined, 'Chọn ngày', _pickDate),
        btn(Icons.today_outlined, 'Hôm nay', isToday ? null : () => setState(() => _date = _today)),
      ],
    );
  }
}

/// Gáy lịch: dải màu cố định phía trên (tờ lịch được xé ra từ đây).
class _Binding extends StatelessWidget {
  const _Binding({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.tetRed, AppColors.primaryDeep, AppColors.tetRed]),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Đóng',
            onPressed: onClose,
            icon: const Icon(Icons.close, color: Colors.white, size: 20),
          ),
          Expanded(
            child: Text(
              'AN KHANG ✿ THỊNH VƯỢNG',
              textAlign: TextAlign.center,
              style: AppText.sans(size: 13, weight: FontWeight.w800, color: const Color(0xFFFFE08A)),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

/// Một tờ lịch. Chia theo tỉ lệ chiều cao để vừa mọi màn hình, chữ lớn dùng FittedBox.
class _BlocPage extends StatelessWidget {
  const _BlocPage({required this.day, required this.today, required this.onPickDate});

  final BlocDay day;
  final DateTime today;

  /// Bấm ô năm → mở lịch chọn ngày.
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final red = day.isSunday || day.holidays.isNotEmpty;
    final dayColor = red ? AppColors.tetRed : AppColors.primaryDark;
    final isToday = day.date == today;
    return ClipPath(
      clipper: _TornTop(),
      child: Container(
        color: AppColors.surface,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Tháng / năm dương
            Expanded(
              flex: 7,
              child: Row(
                children: [
                  Expanded(
                    child: _fit(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(day.monthVi.toUpperCase(), style: AppText.sans(size: 18, weight: FontWeight.w800, color: dayColor)),
                          Text(day.monthEn, style: AppText.serif(size: 14).copyWith(fontStyle: FontStyle.italic, color: AppColors.inkSoft)),
                        ],
                      ),
                      alignment: Alignment.centerLeft,
                    ),
                  ),
                  GestureDetector(
                    onTap: onPickDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: AppColors.tetRed, borderRadius: BorderRadius.circular(8)),
                      child: Text('${day.date.year}', style: AppText.sans(size: 18, weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
            // 2. Ngày dương thật to trên nền màu theme
            Expanded(
              flex: 34,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.primaryBright.withValues(alpha: 0.55), AppColors.surfaceWarm],
                  ),
                ),
                child: Stack(
                  children: [
                    if (isToday)
                      Positioned(
                        top: 8,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: AppColors.primaryDeep, borderRadius: BorderRadius.circular(20)),
                          child: Text('HÔM NAY', style: AppText.sans(size: 10.5, weight: FontWeight.w800, color: AppColors.onPrimary)),
                        ),
                      ),
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: _bigNumber('${day.date.day}', 200, dayColor),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 3. Ngày lễ + ca dao
            Expanded(
              flex: 12,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final h in day.holidays.take(2))
                    _fit(Text(h, style: AppText.sans(size: 14, weight: FontWeight.w800, color: AppColors.tetRed))),
                  if (day.proverb.isNotEmpty)
                    Flexible(
                      child: Text(
                        '“${day.proverb}”',
                        textAlign: TextAlign.center,
                        maxLines: day.holidays.isEmpty ? 3 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.serif(size: 14).copyWith(fontStyle: FontStyle.italic, color: AppColors.inkSoft, height: 1.3),
                      ),
                    ),
                ],
              ),
            ),
            // 4. Thứ
            Expanded(
              flex: 6,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(color: dayColor, borderRadius: BorderRadius.circular(8)),
                child: _fit(
                  Text(
                    '${day.weekdayVi.toUpperCase()}  •  ${day.weekdayEn.toUpperCase()}',
                    style: AppText.sans(size: 18, weight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            // 5. Âm lịch: can chi bên trái, ngày âm thật to bên phải
            Expanded(
              flex: 22,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 11,
                    child: _fit(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('NĂM ${day.yearCanChi.toUpperCase()}', style: AppText.sans(size: 17, weight: FontWeight.w800, color: AppColors.tetRed)),
                          Text(day.lunarMonthLabel.toUpperCase(), style: AppText.sans(size: 14, weight: FontWeight.w800, color: AppColors.ink)),
                          const SizedBox(height: 4),
                          _canChi('Tháng', day.monthCanChi),
                          _canChi('Ngày', day.dayCanChi),
                          _canChi('Giờ', day.hourCanChi),
                        ],
                      ),
                      alignment: Alignment.centerLeft,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 8,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.bgAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: 6,
                            left: 0,
                            right: 0,
                            child: Text(
                              'ÂM LỊCH',
                              textAlign: TextAlign.center,
                              style: AppText.sans(size: 11, weight: FontWeight.w800, color: AppColors.inkMuted),
                            ),
                          ),
                          // Chừa đều trên/dưới bằng chiều cao nhãn → số nằm giữa cả ô.
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 24),
                              child: _bigNumber('${day.lunar.day}', 120, AppColors.primaryDeep),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Divider(height: 1, color: AppColors.line),
            const SizedBox(height: 6),
            // 6. Trực / Hoàng đạo, giờ hoàng đạo, tiết khí, việc nên làm, cung hoàng đạo
            Expanded(
              flex: 15,
              child: _fit(
                SizedBox(
                  width: 360,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _info('', day.reading.status, bold: true),
                      _info('Giờ hoàng đạo: ', day.goodHours.join(', ')),
                      _info('Tiết khí: ', day.solarTermStarts ? '${day.solarTerm} (bắt đầu hôm nay)' : day.solarTerm),
                      _info('Nên làm: ', day.reading.goodActivities.join(', ')),
                      _info('Cung hoàng đạo: ', day.zodiac),
                    ],
                  ),
                ),
                alignment: Alignment.topLeft,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _fit(Widget child, {Alignment alignment = Alignment.center}) =>
      FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);

  /// Số thật to, canh giữa theo nét chữ: font Playfair chừa phía trên (chỗ dấu tiếng Việt)
  /// nhiều hơn phía dưới nên nét số tụt xuống ~6% cỡ chữ — đẩy lên lại cho cân.
  static Widget _bigNumber(String text, double size, Color color) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Transform.translate(
      offset: Offset(0, -0.06 * size),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppText.serif(size: size).copyWith(color: color, fontWeight: FontWeight.w900, height: 1),
      ),
    ),
  );

  Widget _canChi(String label, String value) => Text.rich(
    TextSpan(children: [
      TextSpan(text: '$label ', style: AppText.sans(size: 15, color: AppColors.inkSoft)),
      TextSpan(text: value, style: AppText.sans(size: 15, weight: FontWeight.w700, color: AppColors.primaryDark)),
    ]),
  );

  Widget _info(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Text.rich(
      TextSpan(children: [
        TextSpan(text: label, style: AppText.sans(size: 12.5, weight: FontWeight.w700, color: AppColors.inkSoft)),
        TextSpan(
          text: value,
          style: AppText.sans(size: 12.5, weight: bold ? FontWeight.w700 : FontWeight.w500, color: AppColors.ink),
        ),
      ]),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

/// Mép trên răng cưa như giấy vừa xé khỏi gáy lịch.
class _TornTop extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const tooth = 7.0, depth = 4.0;
    final path = Path()..moveTo(0, depth);
    for (var x = 0.0; x < size.width; x += tooth) {
      path.lineTo(math.min(x + tooth / 2, size.width), 0);
      path.lineTo(math.min(x + tooth, size.width), depth);
    }
    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
