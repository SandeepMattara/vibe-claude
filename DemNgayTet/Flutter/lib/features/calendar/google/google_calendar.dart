import 'package:device_calendar/device_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/calendar_filter.dart';

/// Một sự kiện lịch máy (đã rút gọn cho lịch dương).
class GEvent {
  const GEvent({
    required this.title,
    required this.start,
    required this.end,
    required this.allDay,
    this.location,
    this.meetLink,
    this.description,
    this.calendarName,
    this.accountName,
  });

  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String? location;
  final String? meetLink;
  final String? description;
  final String? calendarName;
  final String? accountName;

  /// Link Meet kèm `authuser` = email của lịch chứa sự kiện, để app Meet vào thẳng
  /// đúng tài khoản thay vì bắt chọn khi máy có nhiều tài khoản Google.
  String? get meetUrl {
    final link = meetLink;
    if (link == null) return null;
    final acc = accountName;
    if (acc == null || !acc.contains('@')) return link;
    final uri = Uri.parse(link);
    return uri.replace(queryParameters: {...uri.queryParameters, 'authuser': acc}).toString();
  }

  static final _meetRe = RegExp(r'https://meet\.google\.com/[a-z0-9\-]+');

  static GEvent? fromDeviceEvent(Event e, {String? calendarName, String? accountName}) {
    final title = e.title?.trim();
    if (title == null || title.isEmpty) return null;
    final allDay = e.allDay ?? false;
    final rawStart = e.start?.toLocal();
    if (rawStart == null) return null;
    final rawEnd = (e.end ?? e.start)!.toLocal();
    // Sự kiện cả ngày: Android lưu mốc 00:00 UTC (sang giờ VN thành 07:00), iOS lưu
    // 00:00 giờ máy. Cộng 12h rồi lấy ngày → ra đúng ngày ở cả hai nền tảng, tránh
    // việc sự kiện 24/12 hiện thêm ở 25/12.
    DateTime dayOf(DateTime t) {
      final m = t.add(const Duration(hours: 12));
      return DateTime(m.year, m.month, m.day);
    }
    final start = allDay ? dayOf(rawStart) : rawStart;
    var end = allDay ? dayOf(rawEnd) : rawEnd;
    // Plugin hay trả end == start cho sự kiện cả ngày → coi như hết vào 00:00 hôm sau
    // (mốc kết thúc không tính), nếu không lưới tháng sẽ không đánh dấu ngày đó.
    if (allDay && !end.isAfter(start)) end = start.add(const Duration(days: 1));
    final desc = e.description;
    final meetLink = desc != null ? _meetRe.firstMatch(desc)?.group(0) : null;
    return GEvent(
      title: title,
      start: start,
      end: end,
      allDay: allDay,
      location: e.location?.trim().isEmpty == true ? null : e.location?.trim(),
      meetLink: meetLink,
      description: desc?.trim().isEmpty == true ? null : desc?.trim(),
      calendarName: calendarName,
      accountName: accountName,
    );
  }

  /// Sự kiện có diễn ra trong ngày [d] không.
  bool occursOn(DateTime d) {
    final dayStart = DateTime(d.year, d.month, d.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    return start.isBefore(dayEnd) &&
        (end.isAfter(dayStart) ||
            (!allDay && end == start && !start.isBefore(dayStart)));
  }
}

/// Đọc (chỉ đọc) lịch có sẵn trên máy — lịch Gmail, lịch công ty Google Workspace,
/// ngày lễ, v.v., miễn là tài khoản đó đã thêm vào điện thoại và bật đồng bộ lịch.
///
/// Không cần đăng nhập Google hay client ID.
/// Cần quyền READ_CALENDAR (Android) / NSCalendarsUsageDescription (iOS).
class GoogleCalendarSync extends ChangeNotifier {
  GoogleCalendarSync._();
  static final instance = GoogleCalendarSync._();

  final _plugin = DeviceCalendarPlugin();

  bool busy = false;
  String? error;

  bool get connected => CalendarFilter.instance.connected;
  dynamic get account => connected ? _Sentinel.instance : null;

  final _months = <int, List<GEvent>>{};

  /// Gọi khi mở màn lịch: CalendarFilter đã load connected state từ startup.
  Future<void> restore() async {
    if (connected) notifyListeners();
  }

  /// Xin quyền và kết nối — delegate sang CalendarFilter.
  Future<void> connect() async {
    busy = true;
    error = null;
    notifyListeners();
    await CalendarFilter.instance.loadCalendars();
    if (!CalendarFilter.instance.connected) {
      error = CalendarFilter.instance.error ?? 'Chưa cấp quyền đọc lịch.';
    } else {
      _months.clear();
    }
    busy = false;
    notifyListeners();
  }

  Future<void> disconnect() async {
    _months.clear();
    error = null;
    await CalendarFilter.instance.disconnect();
    notifyListeners();
  }

  List<GEvent> eventsOn(DateTime d) {
    final list = monthEvents(d.year, d.month);
    return list.where((e) => e.occursOn(d)).toList()
      ..sort((a, b) => a.allDay == b.allDay
          ? a.start.compareTo(b.start)
          : (a.allDay ? -1 : 1));
  }

  List<GEvent> monthEvents(int year, int month) {
    if (!connected) return const [];
    final key = year * 100 + month;
    final cached = _months[key];
    if (cached != null) return cached;
    _loadMonth(year, month);
    return const [];
  }

  Set<int> eventDayKeys(int year, int month) {
    final out = <int>{};
    for (final e in monthEvents(year, month)) {
      var d = DateTime(e.start.year, e.start.month, e.start.day);
      final last =
          e.allDay ? e.end.subtract(const Duration(days: 1)) : e.end;
      for (var i = 0; i < 62 && !d.isAfter(last); i++) {
        if (d.year == year && d.month == month) out.add(d.month * 100 + d.day);
        d = d.add(const Duration(days: 1));
      }
    }
    return out;
  }

  Future<void> _loadMonth(int year, int month) async {
    final key = year * 100 + month;
    if (_months.containsKey(key)) return;
    _months[key] = const []; // placeholder tránh gọi lại
    try {
      // Đảm bảo quyền trước khi lấy calendar
      var perm = await _plugin.hasPermissions();
      if (perm.isSuccess && perm.data != true) {
        perm = await _plugin.requestPermissions();
      }
      if (!perm.isSuccess || perm.data != true) {
        _months.remove(key);
        notifyListeners();
        return;
      }
      final cals = await _plugin.retrieveCalendars();
      if (!cals.isSuccess || cals.data == null) {
        _months.remove(key);
        notifyListeners();
        return;
      }
      // Dùng UTC, thêm 1 ngày đệm để không bỏ sót do lệch múi giờ UTC+7.
      final startUtc = DateTime.utc(year, month, 1).subtract(const Duration(days: 1));
      final endUtc = DateTime.utc(year, month + 1, 1).add(const Duration(days: 2));
      final from = TZDateTime.from(startUtc, tz.UTC);
      final to = TZDateTime.from(endUtc, tz.UTC);
      final filter = CalendarFilter.instance;
      final events = <GEvent>[];
      for (final cal in cals.data!) {
        if (!filter.isSelected(cal.id)) continue;
        final res = await _plugin.retrieveEvents(
          cal.id,
          RetrieveEventsParams(startDate: from, endDate: to),
        );
        if (!res.isSuccess || res.data == null) continue;
        for (final e in res.data!) {
          final g = GEvent.fromDeviceEvent(e, calendarName: cal.name, accountName: cal.accountName);
          if (g != null) events.add(g);
        }
      }
      _months[key] = events;
    } catch (_) {
      _months.remove(key);
    }
    notifyListeners();
  }

  void refresh() {
    _months.clear();
    notifyListeners();
  }
}

/// Sentinel dùng để `account != null` vẫn đúng khi đã kết nối lịch máy.
class _Sentinel {
  _Sentinel._();
  static final instance = _Sentinel._();
  String get email => 'Lịch trên máy';
}
