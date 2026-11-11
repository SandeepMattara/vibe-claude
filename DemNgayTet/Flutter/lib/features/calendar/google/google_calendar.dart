import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Một sự kiện trong Google Calendar (đã rút gọn cho lịch dương).
class GEvent {
  const GEvent({
    required this.title,
    required this.start,
    required this.end,
    required this.allDay,
    this.location,
    this.meetLink,
  });

  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String? location;
  final String? meetLink;

  static GEvent? fromJson(Map<String, dynamic> j) {
    if (j['status'] == 'cancelled') return null;
    final s = j['start'] as Map<String, dynamic>? ?? const {};
    final e = j['end'] as Map<String, dynamic>? ?? const {};
    final allDay = s['date'] != null;
    final start = DateTime.tryParse((s['dateTime'] ?? s['date'] ?? '') as String)?.toLocal();
    final end = DateTime.tryParse((e['dateTime'] ?? e['date'] ?? '') as String)?.toLocal();
    if (start == null) return null;
    return GEvent(
      title: (j['summary'] as String?)?.trim().isNotEmpty == true ? j['summary'] as String : '(Không có tiêu đề)',
      start: start,
      end: end ?? start,
      allDay: allDay,
      location: j['location'] as String?,
      meetLink: j['hangoutLink'] as String?,
    );
  }

  /// Sự kiện có diễn ra trong ngày [d] (giờ máy) không — gồm cả sự kiện kéo dài nhiều ngày.
  bool occursOn(DateTime d) {
    final dayStart = DateTime(d.year, d.month, d.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    // Sự kiện cả ngày: `end` là ngày kế tiếp (độc quyền).
    return start.isBefore(dayEnd) && (end.isAfter(dayStart) || (!allDay && end == start && !start.isBefore(dayStart)));
  }
}

/// Đồng bộ (chỉ đọc) Google Calendar của tài khoản đăng nhập — gồm tài khoản Google Workspace công ty.
///
/// Client ID truyền khi build:
/// `--dart-define=GOOGLE_SERVER_CLIENT_ID=<Web client ID>` (bắt buộc cho Android)
/// `--dart-define=GOOGLE_IOS_CLIENT_ID=<iOS client ID>` (bắt buộc cho iOS)
class GoogleCalendarSync extends ChangeNotifier {
  GoogleCalendarSync._();
  static final instance = GoogleCalendarSync._();

  static const _serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const _iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const _scopes = ['https://www.googleapis.com/auth/calendar.readonly'];
  static const _prefKey = 'calendar.google_sync';

  bool get configured => _serverClientId.isNotEmpty || _iosClientId.isNotEmpty;

  bool _initDone = false;
  bool busy = false;
  String? error;
  GoogleSignInAccount? account;
  bool get connected => account != null;

  /// Sự kiện đã tải, theo khoá tháng `năm*100 + tháng`.
  final _months = <int, List<GEvent>>{};
  final _loading = <int>{};

  Future<void> _init() async {
    if (_initDone) return;
    await GoogleSignIn.instance.initialize(
      clientId: _iosClientId.isEmpty ? null : _iosClientId,
      serverClientId: _serverClientId.isEmpty ? null : _serverClientId,
    );
    _initDone = true;
  }

  /// Gọi khi mở màn lịch: nếu trước đó đã đồng bộ thì đăng nhập lại im lặng.
  Future<void> restore() async {
    if (!configured || connected) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefKey) != true) return;
      await _init();
      account = await GoogleSignIn.instance.attemptLightweightAuthentication();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> connect() async {
    if (!configured) {
      error = 'Ứng dụng chưa được cấu hình Google Client ID.';
      notifyListeners();
      return;
    }
    busy = true;
    error = null;
    notifyListeners();
    try {
      await _init();
      final acc = await GoogleSignIn.instance.authenticate(scopeHint: _scopes);
      await acc.authorizationClient.authorizeScopes(_scopes);
      account = acc;
      _months.clear();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, true);
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled) error = 'Không đăng nhập được Google (${e.code.name}).';
    } catch (e) {
      error = 'Không đăng nhập được Google.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}
    account = null;
    error = null;
    _months.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefKey);
    } catch (_) {}
    notifyListeners();
  }

  /// Sự kiện của ngày [d]; tự tải tháng chứa ngày đó nếu chưa có.
  List<GEvent> eventsOn(DateTime d) {
    final list = monthEvents(d.year, d.month);
    return list.where((e) => e.occursOn(d)).toList()
      ..sort((a, b) => a.allDay == b.allDay ? a.start.compareTo(b.start) : (a.allDay ? -1 : 1));
  }

  /// Sự kiện của một tháng (rỗng khi đang tải hoặc chưa đồng bộ).
  List<GEvent> monthEvents(int year, int month) {
    if (!connected) return const [];
    final key = year * 100 + month;
    final cached = _months[key];
    if (cached != null) return cached;
    if (!_loading.contains(key)) _loadMonth(year, month);
    return const [];
  }

  /// Khoá `tháng*100 + ngày` của các ngày có sự kiện trong tháng — để chấm trên lưới.
  Set<int> eventDayKeys(int year, int month) {
    final out = <int>{};
    for (final e in monthEvents(year, month)) {
      var d = DateTime(e.start.year, e.start.month, e.start.day);
      final last = e.allDay ? e.end.subtract(const Duration(days: 1)) : e.end;
      for (var i = 0; i < 62 && !d.isAfter(last); i++) {
        if (d.year == year && d.month == month) out.add(d.month * 100 + d.day);
        d = d.add(const Duration(days: 1));
      }
    }
    return out;
  }

  Future<void> _loadMonth(int year, int month) async {
    final key = year * 100 + month;
    final acc = account;
    if (acc == null) return;
    _loading.add(key);
    try {
      // Lấy token im lặng; nếu hết hạn quyền thì yêu cầu lại.
      final auth = await acc.authorizationClient.authorizationForScopes(_scopes) ??
          await acc.authorizationClient.authorizeScopes(_scopes);
      final from = DateTime(year, month, 1).toUtc().toIso8601String();
      final to = DateTime(year, month + 1, 1).toUtc().toIso8601String();
      final uri = Uri.https('www.googleapis.com', '/calendar/v3/calendars/primary/events', {
        'timeMin': from,
        'timeMax': to,
        'singleEvents': 'true',
        'orderBy': 'startTime',
        'maxResults': '250',
      });
      final res = await http.get(uri, headers: {'Authorization': 'Bearer ${auth.accessToken}'});
      if (res.statusCode != 200) {
        error = res.statusCode == 403
            ? 'Tài khoản này chưa cho phép ứng dụng đọc lịch (có thể do quản trị viên công ty chặn).'
            : 'Không tải được lịch Google (${res.statusCode}).';
        _months[key] = const [];
      } else {
        final items = (jsonDecode(utf8.decode(res.bodyBytes))['items'] as List? ?? const []);
        _months[key] = [
          for (final j in items) ?GEvent.fromJson(j as Map<String, dynamic>),
        ];
        error = null;
      }
    } catch (_) {
      error = 'Không tải được lịch Google. Kiểm tra mạng rồi thử lại.';
    } finally {
      _loading.remove(key);
      notifyListeners();
    }
  }

  /// Tải lại tháng hiện tại (kéo để làm mới).
  void refresh() {
    _months.clear();
    notifyListeners();
  }
}
