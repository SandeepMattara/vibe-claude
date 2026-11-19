import 'package:flutter/material.dart';

import '../../core/calendar/event_source.dart';
import '../../core/calendar/source_calendar_view.dart';
import '../../core/calendar/sources/buddhist_source.dart';
import '../../core/calendar/sources/catholic_source.dart';
import '../../core/calendar/sources/family_source.dart';
import '../../core/calendar/sources/work_source.dart';
import '../../core/lunar/lunar_core.dart';
import '../../core/theme/app_text.dart';
import '../buddhist/buddhist_screen.dart';
import '../catholic/catholic_header.dart';
import '../family/family_screen.dart';
import 'data/task_store.dart';
import 'widgets/calendar_view.dart';
import 'widgets/task_sheet.dart';

/// Màn lịch duy nhất cho cả 4 loại lịch (Công việc, Gia đình, Công Giáo, Phật giáo).
/// Tab Lịch âm và các mục Gia đình / Công Giáo / Phật giáo trong menu "Thêm"
/// đều mở màn này, chỉ khác loại lịch đang chọn.
class MultiCalendarScreen extends StatefulWidget {
  /// [initialIndex] null: bám theo [selection] (màn trong tab Lịch âm);
  /// có giá trị: màn mở riêng qua route, giữ loại lịch riêng.
  const MultiCalendarScreen({super.key, this.initialIndex});

  final int? initialIndex;

  static const work = 0, family = 1, catholic = 2, buddhist = 3;

  /// Loại lịch đang chọn trong tab Lịch âm; menu chính đặt giá trị này để mở đúng lịch.
  static final selection = ValueNotifier<int>(work);

  @override
  State<MultiCalendarScreen> createState() => _MultiCalendarScreenState();
}

class _MultiCalendarScreenState extends State<MultiCalendarScreen> {
  late final ValueNotifier<int> _index = widget.initialIndex == null
      ? MultiCalendarScreen.selection
      : ValueNotifier<int>(widget.initialIndex!);
  bool _fabExpanded = false;
  DateTime _selectedDate = _todayVn();

  static DateTime _todayVn() {
    final n = LunarCore.nowVn();
    return DateTime(n.year, n.month, n.day);
  }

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
    Color(0xFFFF6D00), // Công Giáo – cam (nền tối)
    Color(0xFFFFCA28), // Phật giáo
  ];

  List<Color> _accentColors(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _accentColorsDark : _accentColorsLight;

  @override
  void initState() {
    super.initState();
    _index.addListener(_onIndexChanged);
  }

  @override
  void dispose() {
    _index.removeListener(_onIndexChanged);
    if (widget.initialIndex != null) _index.dispose();
    super.dispose();
  }

  void _onIndexChanged() {
    if (!mounted) return;
    setState(() {
      _fabExpanded = false;
      _selectedDate = _todayVn();
    });
  }

  void _shift(int delta) => _index.value = (_index.value + delta + _sources.length) % _sources.length;

  void _onSelected(DateTime d) => _selectedDate = d;

  Future<void> _addTask() async {
    setState(() => _fabExpanded = false);
    final task = await showTaskSheet(context, initialDate: _selectedDate, calendar: _sources[_index.value].id);
    if (task != null) await TaskStore.instance.add(task);
  }

  Future<void> _addFamilyEvent() async {
    setState(() => _fabExpanded = false);
    await openAddFamilyEvent(context, date: _selectedDate);
  }

  Future<void> _addPerson() async {
    setState(() => _fabExpanded = false);
    await openAddPerson(context);
  }

  Widget? _buildFab(int index, Color accent) {
    if (index == MultiCalendarScreen.work) return null; // CalendarView có nút riêng

    if (index == MultiCalendarScreen.family) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (_fabExpanded) ...[
            _MiniAction(label: 'Sự kiện gia đình', icon: Icons.family_restroom, color: accent, onTap: _addFamilyEvent),
            const SizedBox(height: 8),
            _MiniAction(label: 'Người thân', icon: Icons.person_add_outlined, color: accent, onTap: _addPerson),
            const SizedBox(height: 8),
            _MiniAction(label: 'Công việc', icon: Icons.check_circle_outline, color: accent, onTap: _addTask),
            const SizedBox(height: 10),
          ],
          FloatingActionButton(
            heroTag: 'calendar_fab',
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

    return FloatingActionButton.extended(
      heroTag: 'calendar_fab',
      backgroundColor: accent,
      foregroundColor: Colors.white,
      onPressed: _addTask,
      icon: const Icon(Icons.add),
      label: const Text('Công việc'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final index = _index.value;
    final source = _sources[index];
    final accent = _accentColors(context)[index];
    return Scaffold(
      appBar: AppBar(
        title: _SwitcherBar(
          label: source.nameVi,
          accentColor: accent,
          onPrev: () => _shift(-1),
          onNext: () => _shift(1),
        ),
        centerTitle: true,
        actions: [
          if (index == MultiCalendarScreen.buddhist)
            IconButton(
              icon: const Icon(Icons.tune_outlined),
              tooltip: 'Cài đặt ngày chay',
              onPressed: () => showFastSettings(context),
            ),
        ],
      ),
      body: GestureDetector(
        onTap: _fabExpanded ? () => setState(() => _fabExpanded = false) : null,
        behavior: HitTestBehavior.translucent,
        child: KeyedSubtree(key: ValueKey(index), child: _body(index, source, accent)),
      ),
      floatingActionButton: _buildFab(index, accent),
    );
  }

  Widget _body(int index, CalendarEventSource source, Color accent) {
    switch (index) {
      case MultiCalendarScreen.work:
        return const CalendarView();
      case MultiCalendarScreen.family:
        return FamilyCalendarBody(accentColor: accent, onSelectedChanged: _onSelected);
      case MultiCalendarScreen.catholic:
        return SourceCalendarView(
          source: source,
          accentColor: accent,
          headerExtension: const CatholicHeader(),
          onSelectedChanged: _onSelected,
        );
      default:
        return SourceCalendarView(
          source: source,
          accentColor: accent,
          headerExtension: BuddhistHeader(accentColor: accent),
          onSelectedChanged: _onSelected,
        );
    }
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({required this.label, required this.icon, required this.color, required this.onTap});

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
            ),
            child: Text(label, style: AppText.sans(size: 13, weight: FontWeight.w600)),
          ),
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
  const _SwitcherBar({required this.label, required this.accentColor, required this.onPrev, required this.onNext});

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
        GestureDetector(
          onTap: onNext,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            child: Text(
              label,
              key: ValueKey(label),
              style: AppText.sans(size: 16, weight: FontWeight.w700, color: accentColor),
            ),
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
