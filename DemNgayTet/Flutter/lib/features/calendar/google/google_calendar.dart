import 'package:device_calendar/device_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  });

  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String? location;
  final String? meetLink;
  final String? description;
  final String? calendarName;

  static final _meetRe = RegExp(r'https://meet\.google\.com/[a-z0-9\-]+');

  static GEvent? fromDeviceEvent(Event e, {String? calendarName}) {
    final title = e.title?.trim();
    if (title == null || title.isEmpty) return null;
    final start = e.start?.toLocal();
    if (start == null) return null;
    final end = (e.end ?? e.start)!.toLocal();
    final desc = e.description;
    final meetLink = desc != null ? _meetRe.firstMatch(desc)?.group(0) : null;
    return GEvent(
      title: title,
      start: start,
      end: end,
      allDay: e.allDay ?? false,
      location: e.location?.trim().isEmpty == true ? null : e.location?.trim(),
      meetLink: meetLink,
      description: desc?.trim().isEmpty == true ? null : desc?.trim(),
      calendarName: calendarName,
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

  static const _prefKey = 'calendar.device_sync';

  final _plugin = DeviceCalendarPlugin();

  bool busy = false;
  String? error;
  bool _connected = false;

  bool get connected => _connected;
  // Giữ tương thích với calendar_view — không còn account Google.
  dynamic get account => _connected ? _Sentinel.instance : null;

  final _months = <int, List<GEvent>>{};

  /// Gọi khi mở màn lịch: nếu trước đó đã cấp quyền thì kết nối lại.
  Future<void> restore() async {
    if (_connected) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefKey) != true) return;
      final perm = await _plugin.hasPermissions();
      if (perm.isSuccess && perm.data == true) {
        _connected = true;
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Xin quyền và kết nối.
  Future<void> connect() async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      var perm = await _plugin.hasPermissions();
      if (perm.isSuccess && perm.data != true) {
        perm = await _plugin.requestPermissions();
      }
      if (perm.isSuccess && perm.data == true) {
        _connected = true;
        _months.clear();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_prefKey, true);
      } else {
        error = 'Chưa cấp quyền đọc lịch. Vào Cài đặt → Quyền ứng dụng → Lịch để bật.';
      }
    } catch (e) {
      error = 'Không đọc được lịch: $e';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    _connected = false;
    error = null;
    _months.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefKey);
    } catch (_) {}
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
    if (!_connected) return const [];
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
      final from = TZDateTime.from(DateTime(year, month, 1), local);
      final to = TZDateTime.from(DateTime(year, month + 1, 1), local);
      final events = <GEvent>[];
      for (final cal in cals.data!) {
        final res = await _plugin.retrieveEvents(
          cal.id,
          RetrieveEventsParams(startDate: from, endDate: to),
        );
        if (!res.isSuccess || res.data == null) continue;
        for (final e in res.data!) {
          final g = GEvent.fromDeviceEvent(e, calendarName: cal.name);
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
