import 'package:device_calendar/device_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Quản lý danh sách calendar được chọn để đồng bộ.
/// null = tất cả (mặc định khi chưa chọn lần nào).
class CalendarFilter extends ChangeNotifier {
  CalendarFilter._();
  static final instance = CalendarFilter._();

  static const _key = 'calendar.selected_ids';
  static const _connectedKey = 'calendar.device_sync';
  // Widget màn hình chính (Kotlin) đọc key chuỗi này: '*' = mọi lịch, 'id1,id2' = các lịch
  // đã chọn, không có key = chưa kết nối. StringList của Flutter bị mã hoá nên native khó đọc.
  static const _widgetKey = 'calendar.widget_ids';
  static const _widgets = MethodChannel('dem_ngay_tet/widgets');

  final _plugin = DeviceCalendarPlugin();

  Set<String>? _selectedIds; // null → tất cả
  List<Calendar> _calendars = [];
  bool _loading = false;
  String? _error;
  bool _connected = false;

  List<Calendar> get calendars => _calendars;
  bool get loading => _loading;
  String? get error => _error;
  bool get connected => _connected;

  bool isSelected(String? id) {
    if (id == null) return true;
    final sel = _selectedIds;
    return sel == null || sel.contains(id);
  }

  Set<String>? get selectedIds => _selectedIds;

  /// Gọi khi khởi động app — đọc selection đã lưu.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_key);
      _selectedIds = raw == null ? null : Set<String>.from(raw);
      _connected = prefs.getBool(_connectedKey) ?? false;
      if (_connected && !prefs.containsKey(_widgetKey)) await _syncWidget(prefs);
    } catch (_) {}
  }

  Future<void> _syncWidget(SharedPreferences prefs) async {
    if (!_connected) {
      await prefs.remove(_widgetKey);
    } else {
      final ids = _selectedIds;
      await prefs.setString(_widgetKey, ids == null ? '*' : ids.join(','));
    }
    try {
      await _widgets.invokeMethod<void>('refresh');
    } catch (_) {}
  }

  /// Gọi khi mở Settings — xin quyền và tải danh sách calendar.
  Future<void> loadCalendars() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      var perm = await _plugin.hasPermissions();
      if (perm.isSuccess && perm.data != true) {
        perm = await _plugin.requestPermissions();
      }
      if (!perm.isSuccess || perm.data != true) {
        _error = 'Chưa cấp quyền đọc lịch. Vào Cài đặt → Quyền ứng dụng → Lịch để bật.';
        _loading = false;
        notifyListeners();
        return;
      }
      final result = await _plugin.retrieveCalendars();
      if (result.isSuccess && result.data != null) {
        _calendars = result.data!;
        _connected = true;
        // Lần đầu chưa có selection → chọn tất cả
        if (_selectedIds == null) {
          _selectedIds = _calendars
              .map((c) => c.id)
              .whereType<String>()
              .toSet();
          _save();
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_connectedKey, true);
        await _syncWidget(prefs);
      } else {
        _error = 'Không tải được danh sách lịch.';
      }
    } catch (e) {
      _error = 'Lỗi: $e';
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> toggle(String calId) async {
    final all = _calendars.map((c) => c.id).whereType<String>().toSet();
    final sel = _selectedIds ?? Set<String>.from(all);
    if (sel.contains(calId)) {
      sel.remove(calId);
    } else {
      sel.add(calId);
    }
    _selectedIds = sel;
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = _selectedIds;
      if (ids == null) {
        await prefs.remove(_key);
      } else {
        await prefs.setStringList(_key, ids.toList());
      }
      await _syncWidget(prefs);
    } catch (_) {}
  }

  Future<void> disconnect() async {
    _connected = false;
    _calendars = [];
    _selectedIds = null;
    _error = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_connectedKey);
      await prefs.remove(_key);
      await _syncWidget(prefs);
    } catch (_) {}
    notifyListeners();
  }
}
