import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tuvi_models.dart';

/// Một thành viên trong mục "Kết hợp lá số người thân" (chỉ giữ trong phiên).
class TuViMember {
  TuViMember({required this.id, required this.label, required this.chart, required this.sourceLabel});

  final String id;
  final String label;

  /// Lá số đã rút gọn bằng `confirmedChart` của web.
  final Json chart;
  final String sourceLabel;
}

/// Trạng thái chung của mục Tử Vi: lá số đang xem dùng cho mọi màn hình.
///
/// Giống web: lá số, vận hạn và nhóm thành viên chỉ sống trong phiên. Phần thêm của app:
/// lần nhập gần nhất và các hồ sơ ngày sinh được lưu CỤC BỘ trên máy (shared_preferences).
class TuViSession extends ChangeNotifier {
  TuViSession._();

  static final TuViSession instance = TuViSession._();

  static const _lastKey = 'tuvi.last_input';
  static const _profilesKey = 'tuvi.profiles';
  static const maxProfiles = 12;
  static const maxMembers = 8;

  /// Kết quả `/api/chart` đang xem (đã gắn `birth.name`, `birth.birthplace`).
  Json? result;
  BirthInput? input;

  /// Chủ đề luận giải đang mở.
  String activeTopic = 'overview';

  /// Ngày tra vận hạn đang chọn. Năm còn dùng làm năm tham chiếu cho bài luận (web: `#forecastYear`).
  int? forecastYear, forecastMonth;
  int? forecastDay = 15;

  /// Kết quả `TuViEngine.forecast` gần nhất: `{report, trace, text}`.
  Json? forecast;

  /// Bài luận đã xem trong phiên (`getAutoReadings` của web) — đưa vào tệp TXT/JSON.
  final Map<String, String> autoReadings = {};

  final List<TuViMember> members = [];
  int _nextMember = 1;

  BirthInput? lastInput;
  List<BirthInput> profiles = [];
  bool _loaded = false;

  bool get hasChart => result != null;
  String get checksum => '${result?['checksum'] ?? ''}';

  /// Tăng mỗi lần đổi lá số để các yêu cầu đang chạy tự bỏ kết quả cũ.
  int generation = 0;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final last = prefs.getString(_lastKey);
      if (last != null) lastInput = BirthInput.fromJson(jsonDecode(last));
      profiles = [
        for (final raw in prefs.getStringList(_profilesKey) ?? const <String>[])
          ?BirthInput.fromJson(jsonDecode(raw)),
      ];
    } catch (_) {
      // Dữ liệu lưu hỏng thì coi như chưa có gì.
    }
    notifyListeners();
  }

  void setChart(Json chart, BirthInput b) {
    generation++;
    result = chart;
    input = b;
    forecast = null;
    activeTopic = 'overview';
    autoReadings.clear();
    lastInput = b;
    notifyListeners();
    _saveLast(b);
  }

  void setTopic(String topic) {
    if (activeTopic == topic) return;
    activeTopic = topic;
    notifyListeners();
  }

  void setForecastDate({int? year, int? month, int? day}) {
    forecastYear = year;
    forecastMonth = month;
    forecastDay = day;
    forecast = null;
    notifyListeners();
  }

  void setForecast(Json? value) {
    forecast = value;
    notifyListeners();
  }

  /// "Xóa kết quả đang hiển thị" của web.
  void clearSession() {
    generation++;
    result = null;
    input = null;
    forecast = null;
    activeTopic = 'overview';
    forecastYear = forecastMonth = null;
    forecastDay = 15;
    autoReadings.clear();
    members.clear();
    notifyListeners();
  }

  TuViMember addMember(Json chart, String label, String sourceLabel) {
    final id = '${_nextMember++}';
    final fallback = 'Thành viên $id';
    final clean = label.trim().isEmpty ? fallback : label.trim();
    final member = TuViMember(
      id: id,
      label: clean.length > 50 ? clean.substring(0, 50) : clean,
      chart: chart,
      sourceLabel: sourceLabel,
    );
    members.add(member);
    notifyListeners();
    return member;
  }

  void removeMember(String id) {
    members.removeWhere((m) => m.id == id);
    notifyListeners();
  }

  Future<void> _saveLast(BirthInput b) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastKey, jsonEncode(b.toJson()));
    } catch (_) {}
  }

  bool isSaved(BirthInput b) => profiles.any((p) => p.identity == b.identity);

  Future<void> saveProfile(BirthInput b) async {
    profiles = [b, ...profiles.where((p) => p.identity != b.identity)].take(maxProfiles).toList();
    notifyListeners();
    await _saveProfiles();
  }

  Future<void> removeProfile(BirthInput b) async {
    profiles = profiles.where((p) => p.identity != b.identity).toList();
    notifyListeners();
    await _saveProfiles();
  }

  /// Xóa mọi thứ app đã lưu trên máy cho mục Tử Vi.
  Future<void> clearStored() async {
    profiles = [];
    lastInput = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_lastKey);
      await prefs.remove(_profilesKey);
    } catch (_) {}
  }

  Future<void> _saveProfiles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_profilesKey, [for (final p in profiles) jsonEncode(p.toJson())]);
    } catch (_) {}
  }
}
