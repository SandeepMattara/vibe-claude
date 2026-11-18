// Nguồn đối chiếu: Giáo hội Phật giáo Việt Nam, Phật lịch chuẩn theo quy định của GHPGVN.
// Một số ngày có thể khác tùy truyền thống từng chùa.

enum BuddhistCategory { phat, botat, chungLe, ngayChay }

class BuddhistHoliday {
  const BuddhistHoliday({
    required this.lunarDay,
    required this.lunarMonth,
    required this.name,
    required this.category,
  });

  final int lunarDay;
  final int lunarMonth;
  final String name;
  final BuddhistCategory category;

  bool get isMonthly => lunarDay == 1 || lunarDay == 15;
}

const kBuddhistHolidays = <BuddhistHoliday>[
  BuddhistHoliday(lunarDay: 1, lunarMonth: 1, name: 'Vía Phật Di Lặc', category: BuddhistCategory.phat),
  BuddhistHoliday(lunarDay: 8, lunarMonth: 2, name: 'Phật Thích Ca Xuất Gia', category: BuddhistCategory.phat),
  BuddhistHoliday(lunarDay: 15, lunarMonth: 2, name: 'Phật Thích Ca Nhập Niết Bàn', category: BuddhistCategory.phat),
  BuddhistHoliday(lunarDay: 19, lunarMonth: 2, name: 'Vía Quán Thế Âm Bồ Tát Đản Sinh', category: BuddhistCategory.botat),
  BuddhistHoliday(lunarDay: 21, lunarMonth: 2, name: 'Vía Phổ Hiền Bồ Tát', category: BuddhistCategory.botat),
  BuddhistHoliday(lunarDay: 4, lunarMonth: 4, name: 'Vía Văn Thù Sư Lợi Bồ Tát', category: BuddhistCategory.botat),
  BuddhistHoliday(lunarDay: 15, lunarMonth: 4, name: 'Phật Đản – Tắm Phật', category: BuddhistCategory.phat),
  BuddhistHoliday(lunarDay: 19, lunarMonth: 6, name: 'Vía Quán Thế Âm Thành Đạo', category: BuddhistCategory.botat),
  BuddhistHoliday(lunarDay: 15, lunarMonth: 7, name: 'Vu Lan Báo Hiếu', category: BuddhistCategory.chungLe),
  BuddhistHoliday(lunarDay: 30, lunarMonth: 7, name: 'Vía Địa Tạng Vương Bồ Tát', category: BuddhistCategory.botat),
  BuddhistHoliday(lunarDay: 19, lunarMonth: 9, name: 'Vía Quán Thế Âm Xuất Gia', category: BuddhistCategory.botat),
  BuddhistHoliday(lunarDay: 17, lunarMonth: 11, name: 'Vía Phật A Di Đà', category: BuddhistCategory.phat),
  BuddhistHoliday(lunarDay: 8, lunarMonth: 12, name: 'Lễ Thành Đạo', category: BuddhistCategory.phat),
];

// Phật lịch = năm dương + 544. (Nguồn: Giáo hội Phật giáo Việt Nam)
int buddhistYear(int solarYear) => solarYear + 544;

// An cư Kiết hạ: 15/4 âm đến 15/7 âm.
const kAnCuStart = (day: 15, month: 4);
const kAnCuEnd = (day: 15, month: 7);
