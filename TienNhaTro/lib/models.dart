import 'package:intl/intl.dart';

/// Cấu hình 1 phòng = 1 tab trong Google Sheet.
/// Các cột A..F giống nhau ở mọi tab:
///   A Ngày · B Tiền phòng · C Điện số mới · D Điện số cũ · E Tiêu thụ · F Tiền điện
/// Khác nhau ở các cột sau F (nước, xe, tổng).
class RoomConfig {
  final String id;
  final String name; // tên ngắn hiển thị
  final String floor; // "Lầu 1"
  final String sheetName; // tên tab trên sheet
  final String? waterCol; // cột Tiền nước (null = phòng không tính nước)
  final String? xeCol; // cột Tiền xe thêm
  final String totalCol; // cột Tổng cộng

  const RoomConfig({
    required this.id,
    required this.name,
    required this.floor,
    required this.sheetName,
    required this.totalCol,
    this.waterCol,
    this.xeCol,
  });

  bool get hasWater => waterCol != null;
  bool get hasXe => xeCol != null;

  /// Cột cuối cùng có dữ liệu (để đọc từ sheet).
  String get lastCol => totalCol;
}

/// Cột "Đã nhận" (ô tick) trên sheet, giống nhau ở cả 4 tab.
const kPaidCol = 'M';

const rooms = <RoomConfig>[
  RoomConfig(
    id: 'ngan',
    name: 'Ngân',
    floor: 'Lầu 1',
    sheetName: 'NGÂN - Lầu 1 - CS',
    waterCol: 'G',
    xeCol: 'H',
    totalCol: 'I',
  ),
  RoomConfig(
    id: 'trung',
    name: 'Trung',
    floor: 'Lầu 1',
    sheetName: 'TRUNG - Lầu 1 - ML',
    totalCol: 'G',
  ),
  RoomConfig(
    id: 'minh',
    name: 'Minh',
    floor: 'Lầu 2',
    sheetName: 'MINH - Lầu 2 - CS',
    waterCol: 'G',
    totalCol: 'H',
  ),
  RoomConfig(
    id: 'tuyen',
    name: 'Tuyền',
    floor: 'Lầu 2',
    sheetName: 'TUYỀN - Lầu 2 - ML',
    totalCol: 'G',
  ),
];

/// 1 dòng = 1 tháng tiền nhà của 1 phòng.
class BillRow {
  DateTime date;
  int rent; // tiền phòng
  int newE; // điện số mới
  int oldE; // điện số cũ
  int price; // đơn giá điện tại thời điểm lập (đ/kWh)
  int water; // tiền nước
  int xe; // tiền xe thêm
  int? sheetRow; // số dòng trên sheet (null = chưa sync lần nào)
  bool dirty; // có thay đổi chưa sync
  bool paid; // đã nhận tiền (cột M trên sheet)
  bool paidTouched; // vừa bật/tắt trên máy này, chưa lên sheet

  BillRow({
    required this.date,
    required this.rent,
    required this.newE,
    required this.oldE,
    required this.price,
    this.water = 0,
    this.xe = 0,
    this.sheetRow,
    this.dirty = true,
    this.paid = false,
    this.paidTouched = false,
  });

  int get used => newE - oldE;
  int get elec => used * price;

  /// Tổng cộng = Tiền phòng + Tiền điện + Tiền nước + Tiền xe.
  int get total => rent + elec + water + xe;

  String get monthKey => DateFormat('yyyy-MM').format(date);

  Map<String, dynamic> toJson() => {
        'date': DateFormat('yyyy-MM-dd').format(date),
        'rent': rent,
        'newE': newE,
        'oldE': oldE,
        'price': price,
        'water': water,
        'xe': xe,
        'row': sheetRow,
        'dirty': dirty,
        'paid': paid,
        'pt': paidTouched,
      };

  factory BillRow.fromJson(Map<String, dynamic> j, {int? defaultPrice}) =>
      BillRow(
        date: DateTime.parse(j['date'] as String),
        rent: (j['rent'] as num).toInt(),
        newE: (j['newE'] as num).toInt(),
        oldE: (j['oldE'] as num).toInt(),
        price: (j['price'] as num?)?.toInt() ?? defaultPrice ?? 3500,
        water: (j['water'] as num?)?.toInt() ?? 0,
        xe: (j['xe'] as num?)?.toInt() ?? 0,
        sheetRow: (j['row'] as num?)?.toInt(),
        dirty: j['dirty'] as bool? ?? false,
        paid: j['paid'] as bool? ?? false,
        paidTouched: j['pt'] as bool? ?? false,
      );
}

final _money = NumberFormat('#,##0', 'en_US');
String money(int v) => '${_money.format(v)} ₫';
String num0(int v) => _money.format(v);
String dmy(DateTime d) => DateFormat('dd/MM/yyyy').format(d);
String monthLabel(String key) {
  final p = key.split('-');
  return 'Tháng ${int.parse(p[1])}/${p[0]}';
}
