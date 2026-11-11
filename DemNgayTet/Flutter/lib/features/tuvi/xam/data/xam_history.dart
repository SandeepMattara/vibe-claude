import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'xam_models.dart';

/// Một lần rút quẻ đã lưu trên máy (web không lưu; đây là phần thêm của app).
class XamHistoryEntry {
  const XamHistoryEntry({required this.system, required this.id, required this.intent, required this.at});

  final XamSystem system;
  final int id;
  final String intent;
  final DateTime at;

  Map<String, dynamic> toJson() =>
      {'system': system.key, 'id': id, 'intent': intent, 'at': at.millisecondsSinceEpoch};

  static XamHistoryEntry? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], at = j['at'];
    if (id is! int || id < 1 || id > 100 || at is! int) return null;
    return XamHistoryEntry(
      system: XamSystem.fromKey(j['system'] as String?),
      id: id,
      intent: (j['intent'] as String?) ?? XamIntent.generalKey,
      at: DateTime.fromMillisecondsSinceEpoch(at),
    );
  }
}

/// Lịch sử rút quẻ — chỉ lưu số quẻ, bộ xăm, chủ đề và thời điểm.
class XamHistoryStore {
  static const _key = 'tuvi.xam.history';
  static const _max = 60;

  Future<List<XamHistoryEntry>> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      if (raw == null) return [];
      return (jsonDecode(raw) as List).map(XamHistoryEntry.fromJson).whereType<XamHistoryEntry>().toList();
    } catch (_) {
      return []; // dữ liệu hỏng thì coi như chưa có lịch sử
    }
  }

  Future<List<XamHistoryEntry>> add(XamHistoryEntry e) async {
    final list = [e, ...await load()];
    if (list.length > _max) list.removeRange(_max, list.length);
    await _save(list);
    return list;
  }

  Future<void> clear() async => (await SharedPreferences.getInstance()).remove(_key);

  Future<void> _save(List<XamHistoryEntry> list) async {
    try {
      await (await SharedPreferences.getInstance())
          .setString(_key, jsonEncode([for (final e in list) e.toJson()]));
    } catch (_) {/* không lưu được cũng không chặn việc xem quẻ */}
  }
}
