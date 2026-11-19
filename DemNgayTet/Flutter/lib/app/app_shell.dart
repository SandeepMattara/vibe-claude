import 'package:flutter/material.dart';

import '../core/layout/responsive.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_text.dart';
import 'routes.dart';
import '../features/holidays/holidays_screen.dart';
import '../features/calendar/multi_calendar_screen.dart';
import '../features/explore/explore_screen.dart';
import '../features/data_backup/data_overview_screen.dart';
import '../features/home/home_screen.dart';
import '../features/news/news_screen.dart';
import '../features/onthisday/on_this_day_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/tuvi/tuvi_home_screen.dart';

/// Một mục của menu chính.
class _NavItem {
  const _NavItem(this.icon, this.active, this.label, this.builder) : route = null, calendar = null;

  /// Mục mở một trang riêng (toàn màn hình, không có thanh menu) thay vì đổi tab.
  const _NavItem.page(this.icon, this.active, this.label, String this.route) : builder = null, calendar = null;

  /// Mục mở tab Lịch âm với loại lịch [calendar] (chỉ số trong [MultiCalendarScreen]).
  const _NavItem.calendar(this.icon, this.active, this.label, int this.calendar) : builder = null, route = null;

  final IconData icon;
  final IconData active;
  final String label;
  final Widget Function()? builder;
  final String? route;
  final int? calendar;
}

/// Khung điều hướng chính: bottom bar trên iPhone, navigation rail trên iPad.
///
/// Bottom bar hiện tối đa [_maxBottom] ô; nếu nhiều mục hơn, ô cuối là "Thêm"
/// và các mục còn lại nằm trong menu bật lên. Thêm mục mới: thêm vào [_items].
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  /// Chuyển mục từ bất kỳ đâu bên trong shell, ví dụ `AppShell.goTo(context, AppShell.tabTuVi)`.
  static void goTo(BuildContext context, int index) =>
      context.findAncestorStateOfType<_AppShellState>()?._select(index);

  static const tabHome = 0, tabCalendar = 1, tabTuVi = 2, tabNews = 3, tabExplore = 4;
  static const tabFamily = 5, tabCatholic = 6, tabBuddhist = 7, tabData = 11, tabSettings = 12;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _maxBottom = 5;

  static final _items = [
    _NavItem(Icons.home_outlined, Icons.home_rounded, 'Trang chủ', () => const HomeScreen()),
    _NavItem(Icons.calendar_month_outlined, Icons.calendar_month, 'Lịch âm', () => const MultiCalendarScreen()),
    _NavItem(Icons.auto_awesome_outlined, Icons.auto_awesome, 'Tử Vi', () => const TuViHomeScreen()),
    _NavItem(Icons.menu_book_outlined, Icons.menu_book, 'Cẩm nang', () => const NewsScreen()),
    _NavItem(Icons.celebration_outlined, Icons.celebration, 'Ngày lễ', () => const HolidaysScreen()),
    _NavItem.calendar(Icons.people_outline, Icons.people, 'Gia đình', MultiCalendarScreen.family),
    _NavItem.calendar(Icons.church_outlined, Icons.church, 'Công Giáo', MultiCalendarScreen.catholic),
    _NavItem.calendar(Icons.brightness_high_outlined, Icons.brightness_high, 'Phật giáo', MultiCalendarScreen.buddhist),
    _NavItem.page(Icons.auto_stories_outlined, Icons.auto_stories, 'Lịch bloc', AppRoutes.bloc),
    _NavItem(Icons.history_edu_outlined, Icons.history_edu, 'Ngày xửa ngày xưa', () => const OnThisDayScreen()),
    _NavItem(Icons.explore_outlined, Icons.explore, 'Khám phá', () => const ExploreScreen()),
    _NavItem(Icons.inventory_2_outlined, Icons.inventory_2, 'Dữ liệu đã nhập', () => const DataOverviewScreen()),
    _NavItem(Icons.settings_outlined, Icons.settings, 'Cài đặt', () => const SettingsScreen()),
  ];

  // Static để giữ mục đang mở khi đổi theme (app dựng lại toàn bộ cây widget).
  static int _index = 0;
  // Mục chỉ được dựng khi mở lần đầu, sau đó giữ nguyên trạng thái.
  late final _built = <int>{0, _index};
  final _moreKey = GlobalKey();

  bool get _hasMore => _items.length > _maxBottom;
  int get _directCount => _hasMore ? _maxBottom - 1 : _items.length;

  void _select(int i) {
    // Gia đình / Công Giáo / Phật giáo là các loại lịch của tab Lịch âm.
    final calendar = _items[i].calendar;
    if (calendar != null) {
      MultiCalendarScreen.selection.value = calendar;
      i = AppShell.tabCalendar;
    }
    final route = _items[i].route;
    if (route != null) {
      Navigator.of(context).pushNamed(route);
      return;
    }
    setState(() {
      _index = i;
      _built.add(i);
    });
  }

  Future<void> _openMore() async {
    final box = _moreKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    if (box == null) return;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final picked = await showMenu<int>(
      context: context,
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.line),
      ),
      // Bật lên ngay phía trên nút "Thêm", canh phải.
      position: RelativeRect.fromLTRB(
        topLeft.dx - 120,
        topLeft.dy - 8 - 56.0 * (_items.length - _directCount),
        overlay.size.width - topLeft.dx - box.size.width + 8,
        overlay.size.height - topLeft.dy + 8,
      ),
      items: [
        for (var i = _directCount; i < _items.length; i++)
          PopupMenuItem<int>(
            value: i,
            height: 52,
            child: Row(
              children: [
                Icon(i == _index ? _items[i].active : _items[i].icon,
                    color: i == _index ? AppColors.primaryDark : AppColors.inkSoft),
                const SizedBox(width: 14),
                Text(_items[i].label,
                    style: AppText.sans(size: 15, weight: i == _index ? FontWeight.w700 : FontWeight.w600)),
              ],
            ),
          ),
      ],
    );
    if (picked != null) _select(picked);
  }

  @override
  Widget build(BuildContext context) {
    final tablet = Responsive.isTablet(context);
    final body = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < _items.length; i++)
          _built.contains(i) ? _items[i].builder?.call() ?? const SizedBox.shrink() : const SizedBox.shrink(),
      ],
    );

    if (!tablet) {
      final inMore = _index >= _directCount;
      return Scaffold(
        body: body,
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
          child: NavigationBar(
            selectedIndex: inMore ? _directCount : _index,
            onDestinationSelected: (i) => i == _directCount && _hasMore ? _openMore() : _select(i),
            destinations: [
              for (var i = 0; i < _directCount; i++)
                NavigationDestination(
                  icon: Icon(_items[i].icon),
                  selectedIcon: Icon(_items[i].active),
                  label: _items[i].label,
                ),
              if (_hasMore)
                NavigationDestination(
                  key: _moreKey,
                  icon: const Icon(Icons.more_horiz),
                  selectedIcon: Icon(inMore ? _items[_index].active : Icons.more_horiz),
                  label: inMore ? _items[_index].label : 'Thêm',
                ),
            ],
          ),
        ),
      );
    }

    // iPad: rail đủ chỗ cho mọi mục, không cần "Thêm".
    return Scaffold(
      body: Row(
        children: [
          SafeArea(
            right: false,
            child: NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: _select,
              labelType: NavigationRailLabelType.all,
              minWidth: 88,
              groupAlignment: -0.85,
              leading: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 12),
                child: Image.asset('assets/common/logo.png', width: 48, height: 48,
                    errorBuilder: (_, _, _) => Icon(Icons.local_florist, color: AppColors.primaryDeep, size: 36)),
              ),
              destinations: [
                for (final t in _items)
                  NavigationRailDestination(
                    icon: Icon(t.icon),
                    selectedIcon: Icon(t.active),
                    label: Text(t.label),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
              ],
            ),
          ),
          VerticalDivider(width: 1, color: AppColors.line),
          Expanded(child: body),
        ],
      ),
    );
  }
}
