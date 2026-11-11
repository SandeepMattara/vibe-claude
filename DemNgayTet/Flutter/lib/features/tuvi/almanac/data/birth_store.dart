import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Ngày giờ sinh (dương lịch, giờ đồng hồ UTC+7) cho lớp đối chiếu riêng của "Ngày tốt".
///
/// Web chỉ dùng lá số trong phiên; app cho phép nhớ trên máy (người dùng có thể xoá).
class AlmanacBirth {
  const AlmanacBirth(this.year, this.month, this.day, this.hour, this.minute);
  final int year, month, day, hour, minute;

  String get label =>
      '${day.toString().padLeft(2, '0')}/${month.toString().padLeft(2, '0')}/$year · ${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  Map<String, int> toJson() => {'y': year, 'm': month, 'd': day, 'h': hour, 'mi': minute};

  static AlmanacBirth? fromJson(Object? j) {
    if (j is! Map) return null;
    final v = [j['y'], j['m'], j['d'], j['h'], j['mi']];
    if (v.any((x) => x is! int)) return null;
    return AlmanacBirth(v[0] as int, v[1] as int, v[2] as int, v[3] as int, v[4] as int);
  }
}

class AlmanacBirthStore {
  static const _key = 'tuvi.almanac.birth';

  Future<AlmanacBirth?> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      return raw == null ? null : AlmanacBirth.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> save(AlmanacBirth? b) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (b == null) {
        await prefs.remove(_key);
      } else {
        await prefs.setString(_key, jsonEncode(b.toJson()));
      }
    } catch (_) {/* không lưu được thì vẫn dùng trong phiên */}
  }
}
