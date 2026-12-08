import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Lưu toàn bộ dữ liệu trên máy (SharedPreferences, dạng JSON).
class Store extends ChangeNotifier {
  static const _kData = 'data_v1';
  static const _kUrl = 'script_url';
  static const _kDel = 'pending_deletes';

  /// Web app Apps Script đã deploy cho sheet "Tiền Thuê Nhà Trọ".
  static const kDefaultScriptUrl =
      'https://script.google.com/macros/s/AKfycbxm5gdkXPlpicDWMfEtTj7ZgVJc60t2-exaRmhJ-x7bx0jSG2dxcF8a6CYYHbf-9dhlAQ/exec';

  final Map<String, List<BillRow>> rows = {for (final r in rooms) r.id: []};
  final Map<String, int> price = {for (final r in rooms) r.id: 3500};
  String scriptUrl = '';

  /// Dòng đã xoá trên app nhưng chưa xoá được trên sheet: (roomId, sheetRow).
  final List<(String, int)> pendingDeletes = [];

  late SharedPreferences _p;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    final saved = _p.getString(_kUrl) ?? '';
    scriptUrl = saved.isEmpty ? kDefaultScriptUrl : saved;
    final raw = _p.getString(_kData) ??
        await rootBundle.loadString('assets/seed.json');
    _decode(jsonDecode(raw) as Map<String, dynamic>);
    for (final e in _p.getStringList(_kDel) ?? const <String>[]) {
      final p = e.split('#');
      pendingDeletes.add((p[0], int.parse(p[1])));
    }
    if (!_p.containsKey(_kData)) await save();
  }

  void _decode(Map<String, dynamic> m) {
    for (final r in rooms) {
      final j = m[r.id] as Map<String, dynamic>?;
      if (j == null) continue;
      price[r.id] = (j['price'] as num?)?.toInt() ?? 3500;
      rows[r.id] = (j['rows'] as List)
          .map((e) => BillRow.fromJson(e as Map<String, dynamic>,
              defaultPrice: price[r.id]))
          .toList();
    }
  }

  Future<void> save() async {
    final m = {
      for (final r in rooms)
        r.id: {
          'price': price[r.id],
          'rows': rows[r.id]!.map((e) => e.toJson()).toList(),
        }
    };
    await _p.setString(_kData, jsonEncode(m));
    notifyListeners();
  }

  Future<void> setScriptUrl(String url) async {
    scriptUrl = url.trim();
    await _p.setString(_kUrl, scriptUrl);
    notifyListeners();
  }

  Future<void> setPrice(String roomId, int v) async {
    price[roomId] = v;
    await save();
  }

  /// Dòng mới cho tháng mới: ngày = hôm nay, điện cũ = điện mới tháng trước,
  /// tiền phòng / nước / xe lấy theo tháng trước.
  BillRow draftNext(String roomId) {
    final list = rows[roomId]!;
    final last = list.isEmpty ? null : list.last;
    final now = DateTime.now();
    return BillRow(
      date: DateTime(now.year, now.month, now.day),
      rent: last?.rent ?? 0,
      oldE: last?.newE ?? 0,
      newE: last?.newE ?? 0,
      price: price[roomId]!,
      water: last?.water ?? 0,
      xe: last?.xe ?? 0,
    );
  }

  Future<void> add(String roomId, BillRow r) async {
    r.dirty = true;
    rows[roomId]!.add(r);
    await save();
  }

  Future<void> updated(BillRow r) async {
    r.dirty = true;
    await save();
  }

  Future<void> setPaid(BillRow r, bool v) async {
    r.paid = v;
    r.paidTouched = true;
    r.dirty = true;
    await save();
  }

  Future<void> remove(String roomId, BillRow r) async {
    rows[roomId]!.remove(r);
    if (r.sheetRow != null) {
      pendingDeletes.add((roomId, r.sheetRow!));
      await _saveDeletes();
    }
    await save();
  }

  Future<void> doneDelete((String, int) p) async {
    pendingDeletes.remove(p);
    await _saveDeletes();
  }

  Future<void> _saveDeletes() => _p.setStringList(
      _kDel, [for (final (id, row) in pendingDeletes) '$id#$row']);

  int get dirtyCount =>
      rows.values.expand((e) => e).where((e) => e.dirty).length;

  /// Thay dữ liệu 1 phòng bằng dữ liệu tải từ sheet.
  Future<void> replaceRoom(String roomId, int p, List<BillRow> list,
      {bool keepLocalPaid = false}) async {
    if (keepLocalPaid) _keepPaid(roomId, list);
    price[roomId] = p;
    rows[roomId] = list;
    await save();
  }

  /// Giữ trạng thái "Đã nhận" trên máy khi sheet chưa có cột này.
  void _keepPaid(String roomId, List<BillRow> list) {
    final paid = {
      for (final r in rows[roomId]!)
        if (r.paid) '${r.date.year}-${r.date.month}-${r.date.day}'
    };
    for (final r in list) {
      r.paid = paid.contains('${r.date.year}-${r.date.month}-${r.date.day}');
    }
  }
}
