import 'package:flutter/material.dart';

import '../../core/calendar/event_source.dart';
import '../../core/calendar/sources/buddhist_source.dart';
import '../../core/calendar/sources/catholic_source.dart';
import '../../core/calendar/sources/family_source.dart';
import '../../core/calendar/sources/work_source.dart';
import '../../core/theme/app_text.dart';
import 'widgets/calendar_view.dart';
import '../../core/calendar/source_calendar_view.dart';
import '../../features/catholic/data/lectionary_cache.dart';
import '../../features/catholic/logic/liturgical_engine.dart';
import '../../features/catholic/yearly_feasts_sheet.dart';
import '../../features/buddhist/logic/buddhist_engine.dart' as be;
import '../../features/buddhist/yearly_holidays_sheet.dart';
import '../../features/family/add_event_screen.dart';
import '../../core/lunar/lunar_core.dart';
import '../../core/widget_bridge/calendar_widget_bridge.dart';
import 'widgets/task_sheet.dart';

class MultiCalendarScreen extends StatefulWidget {
  const MultiCalendarScreen({super.key});

  @override
  State<MultiCalendarScreen> createState() => _MultiCalendarScreenState();
}

class _MultiCalendarScreenState extends State<MultiCalendarScreen> {
  int _activeIndex = 0;
  bool _fabExpanded = false;

  static const _sources = <CalendarEventSource>[
    WorkSource(),
    FamilySource(),
    CatholicSource(),
    BuddhistSource(),
  ];

  static const _accentColorsLight = <Color>[
    Color(0xFF1565C0), // Công việc
    Color(0xFFE65100), // Gia đình
    Color(0xFF7B1FA2), // Công Giáo – tím
    Color(0xFFF57F17), // Phật giáo
  ];

  static const _accentColorsDark = <Color>[
    Color(0xFF42A5F5), // Công việc
    Color(0xFFFF8A65), // Gia đình
    Color(0xFFFF6D00), // Công Giáo – vàng (dark mode)
    Color(0xFFFFCA28), // Phật giáo
  ];

  List<Color> _accentColors(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return dark ? _accentColorsDark : _accentColorsLight;
  }

  void _prev() {
    setState(() { _activeIndex = (_activeIndex - 1 + _sources.length) % _sources.length; _fabExpanded = false; });
    CalendarWidgetBridge.sync().ignore();
  }
  void _next() {
    setState(() { _activeIndex = (_activeIndex + 1) % _sources.length; _fabExpanded = false; });
    CalendarWidgetBridge.sync().ignore();
  }

  void _openTaskSheet() {
    setState(() => _fabExpanded = false);
    showTaskSheet(context, initialDate: DateTime.now());
  }

  void _openAddEvent() {
    setState(() => _fabExpanded = false);
    Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEventScreen()));
  }

  Widget? _buildFab(int index, Color accent) {
    if (index == 0) return null; // Công việc has its own FAB

    if (index == 1) {
      // Gia đình: speed-dial with 2 options
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (_fabExpanded) ...[
            _MiniAction(
              label: 'Sự kiện gia đình',
              icon: Icons.family_restroom,
              color: accent,
              onTap: _openAddEvent,
            ),
            const SizedBox(height: 8),
            _MiniAction(
              label: 'Công việc',
              icon: Icons.check_circle_outline,
              color: accent,
              onTap: _openTaskSheet,
            ),
            const SizedBox(height: 10),
          ],
          FloatingActionButton(
            backgroundColor: accent,
            foregroundColor: Colors.white,
            onPressed: () => setState(() => _fabExpanded = !_fabExpanded),
            child: AnimatedRotation(
              turns: _fabExpanded ? 0.125 : 0,
              duration: const Duration(milliseconds: 200),
              child: const Icon(Icons.add),
            ),
          ),
        ],
      );
    }

    // Công Giáo / Phật giáo: single task FAB
    return FloatingActionButton.extended(
      backgroundColor: accent,
      foregroundColor: Colors.white,
      onPressed: _openTaskSheet,
      icon: const Icon(Icons.add),
      label: const Text('Công việc'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final source = _sources[_activeIndex];
    final accent = _accentColors(context)[_activeIndex];
    return Scaffold(
      appBar: AppBar(
        title: _SwitcherBar(
          label: source.nameVi,
          accentColor: accent,
          onPrev: _prev,
          onNext: _next,
        ),
        centerTitle: true,
      ),
      body: GestureDetector(
        onTap: _fabExpanded ? () => setState(() => _fabExpanded = false) : null,
        behavior: HitTestBehavior.translucent,
        child: _CalendarBody(
          key: ValueKey(_activeIndex),
          source: source,
          accentColor: accent,
          activeIndex: _activeIndex,
        ),
      ),
      floatingActionButton: _buildFab(_activeIndex, accent),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)],
          ),
          child: Text(label, style: AppText.sans(size: 13, weight: FontWeight.w600)),
        ),
        const SizedBox(width: 8),
        FloatingActionButton.small(
          heroTag: label,
          backgroundColor: color,
          foregroundColor: Colors.white,
          onPressed: onTap,
          child: Icon(icon, size: 18),
        ),
      ],
    );
  }
}

class _SwitcherBar extends StatelessWidget {
  const _SwitcherBar({
    required this.label,
    required this.accentColor,
    required this.onPrev,
    required this.onNext,
  });

  final String label;
  final Color accentColor;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: onPrev,
          tooltip: 'Lịch trước',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          child: Text(
            label,
            key: ValueKey(label),
            style: AppText.sans(size: 16, weight: FontWeight.w700, color: accentColor),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: onNext,
          tooltip: 'Lịch sau',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        ),
      ],
    );
  }
}

class _CalendarBody extends StatelessWidget {
  const _CalendarBody({
    super.key,
    required this.source,
    required this.accentColor,
    required this.activeIndex,
  });

  final CalendarEventSource source;
  final Color accentColor;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    // Index 0 = Công việc — use existing full CalendarView.
    if (activeIndex == 0) return const CalendarView();

    // Index 1 = Gia đình
    if (activeIndex == 1) {
      return SourceCalendarView(source: source);
    }

    // Index 2 = Công Giáo
    if (activeIndex == 2) {
      return SourceCalendarView(
        source: source,
        headerExtension: const _CatholicHeader(),
      );
    }

    // Index 3 = Phật giáo
    return SourceCalendarView(
      source: source,
      headerExtension: _BuddhistHeader(accentColor: accentColor),
    );
  }
}

class _CatholicHeader extends StatefulWidget {
  const _CatholicHeader();

  @override
  State<_CatholicHeader> createState() => _CatholicHeaderState();
}

class _CatholicHeaderState extends State<_CatholicHeader> {
  String? _ref;

  static const _accent = Color(0xFFFF6D00);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ref = await LectionaryCache.instance.getReferenceForDay(DateTime.now());
    if (mounted) setState(() => _ref = ref);
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final info = LiturgicalEngine.instance.dayInfo(today);
    final colorStrip = info?.color.toFlutterColor() ?? const Color(0xFF7B1FA2);

    // Next feast
    LiturgicalDay? nextFeast;
    for (var m = today.month; m <= 12; m++) {
      final feasts = LiturgicalEngine.instance.feastDaysInMonth(today.year, m);
      final upcoming = feasts.where((f) => f.date.isAfter(today)).toList();
      if (upcoming.isNotEmpty) {
        nextFeast = upcoming.first;
        break;
      }
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(width: 4, height: 36, color: colorStrip, margin: const EdgeInsets.only(right: 10)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (info?.name != null)
                        Text(info!.name!, style: AppText.bodyStrong.copyWith(fontSize: 14)),
                      if (info?.season != null)
                        Text(info!.season.nameVi, style: AppText.caption),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colorStrip.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    info?.color.nameVi ?? '',
                    style: AppText.sans(size: 12, weight: FontWeight.w700, color: colorStrip),
                  ),
                ),
              ],
            ),
            if (_ref != null) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.menu_book_outlined, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Lời Chúa hôm nay: $_ref', style: AppText.caption),
                  ),
                ],
              ),
            ],
            if (nextFeast != null) ...[
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Builder(builder: (ctx) {
                final f = nextFeast!;
                final accent = Theme.of(ctx).brightness == Brightness.dark
                    ? const Color(0xFFFF6D00)
                    : const Color(0xFF7B1FA2);
                return Text(
                  'Lễ tiếp theo: ${f.name ?? f.season.nameVi} · '
                  '${f.date.day.toString().padLeft(2, '0')}/${f.date.month.toString().padLeft(2, '0')}',
                  style: AppText.caption.copyWith(color: accent, fontWeight: FontWeight.w800, fontSize: 14),
                );
              }),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => showYearlyFeastsSheet(context, today.year),
                icon: const Icon(Icons.list, size: 16),
                label: const Text('Xem tất cả lễ trong năm'),
                style: TextButton.styleFrom(
                  foregroundColor: _accent,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  textStyle: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BuddhistHeader extends StatelessWidget {
  const _BuddhistHeader({required this.accentColor});

  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final now = LunarCore.nowVn();
    final today = DateTime.now();
    final buddYear = be.buddhistYear(now.year);
    final isAnCu = be.BuddhistEngine.instance.isAnCu(now);
    final quote = be.todayBuddhistQuote(now);
    final quoteSource = be.todayBuddhistQuoteSource(now);

    // Next Buddhist holiday
    final allEvents = be.BuddhistEngine.instance.eventsForYear(now.year);
    final nextEvent = allEvents
        .where((e) => e.solar.isAfter(today))
        .firstOrNull;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.brightness_high, color: accentColor, size: 20),
                const SizedBox(width: 8),
                Text('Phật lịch $buddYear', style: AppText.bodyStrong.copyWith(color: accentColor)),
                if (isAnCu) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('An cư Kiết hạ', style: AppText.sans(size: 11, color: accentColor, weight: FontWeight.w700)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Text('"$quote"', style: AppText.body.copyWith(fontStyle: FontStyle.italic, fontSize: 13)),
            const SizedBox(height: 4),
            Text('— $quoteSource', style: AppText.caption),
            if (nextEvent != null) ...[
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Text(
                'Lễ tiếp theo: ${nextEvent.name} · '
                '${nextEvent.solar.day.toString().padLeft(2, '0')}/${nextEvent.solar.month.toString().padLeft(2, '0')}',
                style: AppText.caption.copyWith(color: accentColor, fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => showYearlyHolidaysSheet(context, now.year),
                icon: const Icon(Icons.list, size: 16),
                label: const Text('Xem tất cả ngày lễ'),
                style: TextButton.styleFrom(
                  foregroundColor: accentColor,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  textStyle: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

