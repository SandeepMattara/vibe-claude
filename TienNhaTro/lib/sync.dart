import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import 'models.dart';
import 'store.dart';

/// Đồng bộ với Google Sheet qua Apps Script web app (apps_script/Code.gs).
class SheetSync {
  final Store store;
  SheetSync(this.store);

  Uri get _url {
    if (store.scriptUrl.isEmpty) {
      throw Exception('Chưa nhập URL Apps Script (nút ⚙).');
    }
    return Uri.parse(store.scriptUrl);
  }

  /// Ô cần ghi cho 1 dòng, theo đúng công thức của tab đó trên sheet.
  Map<String, dynamic> _cells(RoomConfig c, BillRow b, int sheetPrice) {
    final parts = ['B{r}', 'F{r}'];
    final cells = <String, dynamic>{
      'A': {'date': DateFormat('yyyy-MM-dd').format(b.date)},
      'B': b.rent,
      'C': b.newE,
      'D': b.oldE,
      'E': '=C{r}-D{r}',
      // Giữ công thức gốc =E*$C$1; nếu đơn giá dòng này khác C1 thì ghi số cố định.
      'F': b.price == sheetPrice ? r'=E{r}*$C$1' : '=E{r}*${b.price}',
    };
    if (c.waterCol != null) {
      cells[c.waterCol!] = b.water;
      parts.add('${c.waterCol}{r}');
    }
    if (c.xeCol != null) {
      cells[c.xeCol!] = b.xe;
      parts.add('${c.xeCol}{r}');
    }
    cells[c.totalCol] = '=${parts.join('+')}';
    cells[kPaidCol] = b.paid;
    return cells;
  }

  /// Đẩy các dòng mới/đã sửa lên sheet. Trả về số dòng đã ghi.
  Future<int> push() async {
    final sheets = <Map<String, dynamic>>[];
    final byId = <String, BillRow>{};
    for (final c in rooms) {
      final items = <Map<String, dynamic>>[];
      final list = store.rows[c.id]!;
      for (var i = 0; i < list.length; i++) {
        final b = list[i];
        if (!b.dirty) continue;
        final id = '${c.id}#$i';
        byId[id] = b;
        items.add({
          'id': id,
          'row': b.sheetRow,
          'cells': _cells(c, b, store.price[c.id]!),
        });
      }
      if (items.isNotEmpty) sheets.add({'sheet': c.sheetName, 'items': items});
    }
    if (sheets.isEmpty) return 0;

    final res = await _post({'action': 'push', 'sheets': sheets});
    for (final r in (res['results'] as List)) {
      final b = byId[r['id']];
      if (b == null) continue;
      b.sheetRow = (r['row'] as num).toInt();
      b.dirty = false;
      b.paidTouched = false;
    }
    await store.save();
    return byId.length;
  }

  /// Đọc dữ liệu 1 phòng trên sheet (không ghi gì vào app).
  Future<SheetRoom> fetch(RoomConfig c) async {
    final res = await _get({'action': 'pull', 'sheet': c.sheetName});
    final price = (res['price'] as num).toInt();
    int col(String letter) => letter.codeUnitAt(0) - 'A'.codeUnitAt(0);
    int n(dynamic v) => v is num ? v.round() : (int.tryParse('$v') ?? 0);

    final list = <BillRow>[];
    var hasPaid = false;
    final paidIdx = col(kPaidCol);
    for (final r in (res['rows'] as List)) {
      final cells = r['cells'] as List;
      if (cells.length > paidIdx) hasPaid = true;
      final date = _parseDate(cells[0]);
      if (date == null) continue;
      final used = n(cells[4]);
      final elec = n(cells[5]);
      list.add(BillRow(
        date: date,
        rent: n(cells[1]),
        newE: n(cells[2]),
        oldE: n(cells[3]),
        // Suy ra đơn giá thực của dòng (phòng khi dòng đó dùng giá khác C1).
        price: used > 0 && elec % used == 0 ? elec ~/ used : price,
        water: c.waterCol == null ? 0 : n(cells[col(c.waterCol!)]),
        xe: c.xeCol == null ? 0 : n(cells[col(c.xeCol!)]),
        sheetRow: (r['row'] as num).toInt(),
        dirty: false,
        paid: cells.length > paidIdx && cells[paidIdx] == true,
      ));
    }
    return SheetRoom(price, list, hasPaid: hasPaid);
  }

  /// So sánh app với sheet cho cả 4 phòng.
  Future<SyncDiff> diff() async {
    final fetched = await Future.wait(rooms.map(fetch));
    final out = <String, RoomDiff>{};
    for (var i = 0; i < rooms.length; i++) {
      out[rooms[i].id] = RoomDiff.compare(store.rows[rooms[i].id]!, fetched[i]);
    }
    return SyncDiff(out);
  }

  /// Ghi đè dữ liệu app bằng dữ liệu sheet đã tải ở bước [diff].
  Future<void> applyPull(SyncDiff d) async {
    for (final c in rooms) {
      final rd = d.rooms[c.id]!;
      if (rd.isSame) continue;
      await store.replaceRoom(c.id, rd.sheet.price, rd.sheet.rows,
          keepLocalPaid: !rd.sheet.hasPaid);
    }
  }

  /// Chỉ đẩy những dòng thực sự khác với sheet (theo kết quả [diff]).
  Future<int> applyPush(SyncDiff d) async {
    for (final c in rooms) {
      final rd = d.rooms[c.id]!;
      for (final (a, s) in rd.changed) {
        if (!a.paidTouched && rd.sheet.hasPaid) a.paid = s.paid;
      }
      final need = {...rd.onlyApp, ...rd.changed.map((e) => e.$1)};
      for (final b in store.rows[c.id]!) {
        b.dirty = need.contains(b);
      }
    }
    return push();
  }

  /// Xoá nội dung 1 dòng trên sheet (A..Tổng cộng và ô Đã nhận); ghi chú bên cạnh giữ nguyên.
  Future<void> clearRow(RoomConfig c, int row) async {
    final cells = <String, dynamic>{
      for (var ch = 'A'.codeUnitAt(0); ch <= c.totalCol.codeUnitAt(0); ch++)
        String.fromCharCode(ch): '',
      kPaidCol: '',
    };
    await _post({
      'action': 'push',
      'sheets': [
        {
          'sheet': c.sheetName,
          'items': [
            {'id': 'del', 'row': row, 'cells': cells}
          ],
        }
      ],
    });
  }

  /// Ghi ngay trạng thái "Đã nhận" của 1 tháng lên sheet (chỉ ô cột M).
  /// Dòng chưa có trên sheet thì bỏ qua (sẽ lên cùng lần Sync).
  Future<bool> pushPaid(RoomConfig c, BillRow b) async {
    if (b.sheetRow == null || store.scriptUrl.isEmpty) return false;
    await _post({
      'action': 'push',
      'sheets': [
        {
          'sheet': c.sheetName,
          'items': [
            {'id': 'paid', 'row': b.sheetRow, 'cells': {kPaidCol: b.paid}}
          ],
        }
      ],
    });
    return true;
  }

  /// Tạo cột "Đã nhận" trên sheet (1 lần); tháng trước [before] tick sẵn.
  Future<void> setupPaid(DateTime before) => _post({
        'action': 'setupPaid',
        'before': DateFormat('yyyy-MM-dd').format(before),
        'sheets': rooms.map((r) => r.sheetName).toList(),
      });

  /// Bỏ đánh dấu "chưa sync" khi đã xác nhận app và sheet giống nhau.
  Future<void> markClean() async {
    for (final b in store.rows.values.expand((e) => e)) {
      b.dirty = false;
    }
    await store.save();
  }

  DateTime? _parseDate(dynamic v) {
    final s = '$v'.trim();
    final iso = DateTime.tryParse(s);
    if (iso != null) return iso;
    final p = s.split('/'); // dạng chữ "29/4/2022"
    if (p.length == 3) {
      final d = int.tryParse(p[0]), m = int.tryParse(p[1]), y = int.tryParse(p[2]);
      if (d != null && m != null && y != null) return DateTime(y, m, d);
    }
    return null;
  }

  Future<Map<String, dynamic>> _get(Map<String, String> q) async {
    final r = await http
        .get(_url.replace(queryParameters: q))
        .timeout(const Duration(seconds: 60));
    return _decode(r);
  }

  Future<Map<String, dynamic>> _post(Map<String, dynamic> body) async {
    final client = http.Client();
    try {
      // Apps Script trả 302 sang googleusercontent; POST không tự follow nên tự GET.
      var r = await client
          .post(_url,
              headers: {'Content-Type': 'text/plain;charset=utf-8'},
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 90));
      if (r.statusCode == 302 || r.statusCode == 303) {
        final loc = r.headers['location'];
        if (loc != null) r = await client.get(Uri.parse(loc));
      }
      return _decode(r);
    } finally {
      client.close();
    }
  }

  Map<String, dynamic> _decode(http.Response r) {
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    final Map<String, dynamic> j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw Exception(
          'Apps Script không trả JSON. Kiểm tra lại URL và quyền "Anyone".');
    }
    if (j['ok'] != true) throw Exception(j['error'] ?? 'Lỗi không rõ');
    return j;
  }
}


class SheetRoom {
  final int price;
  final List<BillRow> rows;
  final bool hasPaid; // script đã hỗ trợ cột "Đã nhận"
  SheetRoom(this.price, this.rows, {this.hasPaid = false});
}

/// Khác biệt giữa app và sheet của 1 phòng.
class RoomDiff {
  final SheetRoom sheet;
  final List<BillRow> onlyApp; // app có, sheet chưa có
  final List<BillRow> onlySheet; // sheet có, app chưa có
  final List<(BillRow, BillRow)> changed; // (app, sheet) cùng dòng nhưng khác số

  /// Chỉ khác "Đã nhận" và máy này không bấm → sheet mới hơn, Sync lên bỏ qua.
  final List<(BillRow, BillRow)> paidOnSheet;

  RoomDiff(this.sheet, this.onlyApp, this.onlySheet, this.changed,
      this.paidOnSheet);

  bool get isSame =>
      onlyApp.isEmpty &&
      onlySheet.isEmpty &&
      changed.isEmpty &&
      paidOnSheet.isEmpty;

  static bool same(BillRow a, BillRow b, {bool paid = true}) =>
      (!paid || a.paid == b.paid) &&
      a.date.year == b.date.year &&
      a.date.month == b.date.month &&
      a.date.day == b.date.day &&
      a.rent == b.rent &&
      a.newE == b.newE &&
      a.oldE == b.oldE &&
      a.total == b.total;

  factory RoomDiff.compare(List<BillRow> app, SheetRoom sheet) {
    final byRow = {for (final s in sheet.rows) s.sheetRow!: s};
    final used = <int>{};
    final onlyApp = <BillRow>[];
    final changed = <(BillRow, BillRow)>[];
    final paidOnSheet = <(BillRow, BillRow)>[];
    void classify(BillRow a, BillRow s) {
      if (same(a, s, paid: sheet.hasPaid)) return;
      if (sheet.hasPaid && same(a, s, paid: false) && !a.paidTouched) {
        paidOnSheet.add((a, s));
      } else {
        changed.add((a, s));
      }
    }
    for (final a in app) {
      final s = a.sheetRow == null ? null : byRow[a.sheetRow];
      if (s == null) {
        onlyApp.add(a);
      } else {
        used.add(s.sheetRow!);
        classify(a, s);
      }
    }
    // Dòng app chưa có số dòng sheet nhưng sheet đã có cùng ngày
    // (vd. máy khác đã sync) → ghép lại, tránh ghi trùng.
    final onlySheet =
        sheet.rows.where((s) => !used.contains(s.sheetRow)).toList();
    for (final a in [...onlyApp]) {
      final i = onlySheet.indexWhere((s) =>
          s.date.year == a.date.year &&
          s.date.month == a.date.month &&
          s.date.day == a.date.day);
      if (i < 0) continue;
      final s = onlySheet.removeAt(i);
      onlyApp.remove(a);
      a.sheetRow = s.sheetRow;
      classify(a, s);
    }
    return RoomDiff(sheet, onlyApp, onlySheet, changed, paidOnSheet);
  }
}

class SyncDiff {
  final Map<String, RoomDiff> rooms;
  SyncDiff(this.rooms);
  bool get isSame => rooms.values.every((r) => r.isSame);
}
