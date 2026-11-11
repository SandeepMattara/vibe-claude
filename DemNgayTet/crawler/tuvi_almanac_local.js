/* Bản tái tạo PHÍA THIẾT BỊ của GET /api/almanac?date=YYYY-MM-DD (tuvi-ai-three.vercel.app).
 * Server dùng lunar-javascript 1.7.7 + một lớp ánh xạ riêng (không công khai). Lớp ánh xạ
 * dưới đây được dựng lại bằng kiểm thử đối chiếu với các phản hồi thật trong
 * crawler/tuvi_almanac_fixtures/ (xem tuvi_almanac_verify.py).
 * Cần các global Solar, LunarUtil của crawler/vendor/lunar.js. Cú pháp ES5 (QuickJS/JSC).
 */
var AlmanacEngine = (function () {
  'use strict';
  var RULESET = 'TVAI-ALMANAC-R1-20261108';
  var CAL_RULESET = 'TVAI-R3-VNUTC7-IZTRO2.6.5-TVAI1-LUNAR1.7.7-SECT2';
  var CONVENTION = 'Tháng Can Chi, Trực, thần ngày và bảng nghi kỵ cùng dùng tháng tiết khí tại 12:00 UTC+7. Ngày chuyển tiết có thể đổi kết quả trong ngày; xem mốc giờ bên dưới. Không gắn nhãn toàn bộ là Ngọc Hạp Thông Thư.';

  var GAN = {'甲': 'Giáp', '乙': 'Ất', '丙': 'Bính', '丁': 'Đinh', '戊': 'Mậu', '己': 'Kỷ', '庚': 'Canh', '辛': 'Tân', '壬': 'Nhâm', '癸': 'Quý'};
  var ZHI_ORDER = '子丑寅卯辰巳午未申酉戌亥';
  var ZHI_VI = ['Tý', 'Sửu', 'Dần', 'Mão', 'Thìn', 'Tỵ', 'Ngọ', 'Mùi', 'Thân', 'Dậu', 'Tuất', 'Hợi'];
  var SHEN = {'青龙': 'Thanh Long', '明堂': 'Minh Đường', '天刑': 'Thiên Hình', '朱雀': 'Chu Tước', '金匮': 'Kim Quỹ', '天德': 'Thiên Đức',
    '白虎': 'Bạch Hổ', '玉堂': 'Ngọc Đường', '天牢': 'Thiên Lao', '玄武': 'Huyền Vũ', '司命': 'Tư Mệnh', '勾陈': 'Câu Trần'};
  var GOOD_SHEN = {'青龙': 1, '明堂': 1, '金匮': 1, '天德': 1, '玉堂': 1, '司命': 1};
  var XING = {'建': 'Kiến', '除': 'Trừ', '满': 'Mãn', '平': 'Bình', '定': 'Định', '执': 'Chấp', '破': 'Phá', '危': 'Nguy', '成': 'Thành', '收': 'Thu', '开': 'Khai', '闭': 'Bế'};
  var XIU = {'角': 'Giác', '亢': 'Cang', '氐': 'Đê', '房': 'Phòng', '心': 'Tâm', '尾': 'Vĩ', '箕': 'Cơ', '斗': 'Đẩu', '牛': 'Ngưu', '女': 'Nữ', '虚': 'Hư', '危': 'Nguy', '室': 'Thất', '壁': 'Bích',
    '奎': 'Khuê', '娄': 'Lâu', '胃': 'Vị', '昴': 'Mão', '毕': 'Tất', '觜': 'Chủy', '参': 'Sâm', '井': 'Tỉnh', '鬼': 'Quỷ', '柳': 'Liễu', '星': 'Tinh', '张': 'Trương', '翼': 'Dực', '轸': 'Chẩn'};
  var DIR = {'东': 'Đông', '东南': 'Đông Nam', '南': 'Nam', '西南': 'Tây Nam', '西': 'Tây', '西北': 'Tây Bắc', '北': 'Bắc', '东北': 'Đông Bắc', '中': 'Trung cung',
    '正东': 'Đông', '正南': 'Nam', '正西': 'Tây', '正北': 'Bắc'};
  var TERM = {'冬至': 'Đông chí', '小寒': 'Tiểu hàn', '大寒': 'Đại hàn', '立春': 'Lập xuân', '雨水': 'Vũ thủy', '惊蛰': 'Kinh trập', '春分': 'Xuân phân', '清明': 'Thanh minh',
    '谷雨': 'Cốc vũ', '立夏': 'Lập hạ', '小满': 'Tiểu mãn', '芒种': 'Mang chủng', '夏至': 'Hạ chí', '小暑': 'Tiểu thử', '大暑': 'Đại thử', '立秋': 'Lập thu', '处暑': 'Xử thử',
    '白露': 'Bạch lộ', '秋分': 'Thu phân', '寒露': 'Hàn lộ', '霜降': 'Sương giáng', '立冬': 'Lập đông', '小雪': 'Tiểu tuyết', '大雪': 'Đại tuyết'};
  // Khoá viết hoa của lunar-javascript cho tiết khí năm kề.
  var TERM_KEY = {DONG_ZHI: '冬至', XIAO_HAN: '小寒', DA_HAN: '大寒', LI_CHUN: '立春', YU_SHUI: '雨水', JING_ZHE: '惊蛰', DA_XUE: '大雪'};
  // Nhãn nghi/kỵ: lấy đúng nhãn server trả trong fixture; mục y tế/sinh sản gắn "(tập tục)".
  var YJ = /*VOCAB*/{};
  // Mục chưa từng gặp trong fixture: nhãn do app tự dịch (có thể khác chữ của server).
  var YJ_GUESS = {'定磉': 'Đặt chân tảng', '开柱眼': 'Đục lỗ cột', '开生坟': 'Xây sinh phần', '取渔': 'Đánh cá', '开厕': 'Làm nhà vệ sinh',
    '开渠': 'Khơi mương', '分居': 'Ra ở riêng', '雇佣': 'Thuê người làm', '合寿木': 'Đóng thọ mộc', '筑堤': 'Đắp đê', '架马': 'Dựng giàn gác',
    '问名': 'Hỏi tên tuổi (lễ cưới)', '修门': 'Sửa cửa', '断蚁': 'Diệt mối', '割蜜': 'Lấy mật ong', '归岫': 'Về núi (an trí)', '普渡': 'Lễ phổ độ',
    '乘船': 'Đi thuyền', '归宁': 'Về thăm nhà cha mẹ'};
  for (var g in YJ_GUESS) if (!YJ[g]) YJ[g] = YJ_GUESS[g];
  var MEDICAL = /*MEDICAL*/{};

  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function ganZhiVi(gz) { return GAN[gz.charAt(0)] + ' ' + ZHI_VI[ZHI_ORDER.indexOf(gz.charAt(1))]; }

  // ---- Âm lịch Việt Nam (Hồ Ngọc Đức), múi giờ +7 ----
  var PI = Math.PI, TZ = 7;
  function jdFromDate(dd, mm, yy) {
    var a = Math.floor((14 - mm) / 12), y = yy + 4800 - a, m = mm + 12 * a - 3;
    var jd = dd + Math.floor((153 * m + 2) / 5) + 365 * y + Math.floor(y / 4) - Math.floor(y / 100) + Math.floor(y / 400) - 32045;
    if (jd < 2299161) jd = dd + Math.floor((153 * m + 2) / 5) + 365 * y + Math.floor(y / 4) - 32083;
    return jd;
  }
  function newMoon(k) {
    var T = k / 1236.85, T2 = T * T, T3 = T2 * T, dr = PI / 180;
    var Jd1 = 2415020.75933 + 29.53058868 * k + 0.0001178 * T2 - 0.000000155 * T3;
    Jd1 = Jd1 + 0.00033 * Math.sin((166.56 + 132.87 * T - 0.009173 * T2) * dr);
    var M = 359.2242 + 29.10535608 * k - 0.0000333 * T2 - 0.00000347 * T3;
    var Mpr = 306.0253 + 385.81691806 * k + 0.0107306 * T2 + 0.00001236 * T3;
    var F = 21.2964 + 390.67050646 * k - 0.0016528 * T2 - 0.00000239 * T3;
    var C1 = (0.1734 - 0.000393 * T) * Math.sin(M * dr) + 0.0021 * Math.sin(2 * dr * M);
    C1 = C1 - 0.4068 * Math.sin(Mpr * dr) + 0.0161 * Math.sin(dr * 2 * Mpr);
    C1 = C1 - 0.0004 * Math.sin(dr * 3 * Mpr);
    C1 = C1 + 0.0104 * Math.sin(dr * 2 * F) - 0.0051 * Math.sin(dr * (M + Mpr));
    C1 = C1 - 0.0074 * Math.sin(dr * (M - Mpr)) + 0.0004 * Math.sin(dr * (2 * F + M));
    C1 = C1 - 0.0004 * Math.sin(dr * (2 * F - M)) - 0.0006 * Math.sin(dr * (2 * F + Mpr));
    C1 = C1 + 0.0010 * Math.sin(dr * (2 * F - Mpr)) + 0.0005 * Math.sin(dr * (2 * Mpr + M));
    var deltat = T < -11 ? 0.001 + 0.000839 * T + 0.0002261 * T2 - 0.00000845 * T3 - 0.000000081 * T * T3 : -0.000278 + 0.000265 * T + 0.000262 * T2;
    return Math.floor(Jd1 + C1 - deltat + 0.5 + TZ / 24);
  }
  function sunLong(jdn) {
    var T = (jdn - 2451545.5 - TZ / 24) / 36525, T2 = T * T, dr = PI / 180;
    var M = 357.52910 + 35999.05030 * T - 0.0001559 * T2 - 0.00000048 * T * T2;
    var L0 = 280.46645 + 36000.76983 * T + 0.0003032 * T2;
    var DL = (1.914600 - 0.004817 * T - 0.000014 * T2) * Math.sin(dr * M);
    DL = DL + (0.019993 - 0.000101 * T) * Math.sin(dr * 2 * M) + 0.000290 * Math.sin(dr * 3 * M);
    var L = (L0 + DL) * dr;
    L = L - PI * 2 * Math.floor(L / (PI * 2));
    return Math.floor(L / PI * 6);
  }
  function month11(yy) {
    var off = jdFromDate(31, 12, yy) - 2415021;
    var k = Math.floor(off / 29.530588853), nm = newMoon(k);
    if (sunLong(nm) >= 9) nm = newMoon(k - 1);
    return nm;
  }
  function leapOffset(a11) {
    var k = Math.floor((a11 - 2415021.076998695) / 29.530588853 + 0.5), last, i = 1, arc = sunLong(newMoon(k + i));
    do { last = arc; i++; arc = sunLong(newMoon(k + i)); } while (arc !== last && i < 14);
    return i - 1;
  }
  function lunarVN(dd, mm, yy) {
    var dayNumber = jdFromDate(dd, mm, yy), k = Math.floor((dayNumber - 2415021.076998695) / 29.530588853);
    var monthStart = newMoon(k + 1);
    if (monthStart > dayNumber) monthStart = newMoon(k);
    var a11 = month11(yy), b11 = a11, lunarYear;
    if (a11 >= monthStart) { lunarYear = yy; a11 = month11(yy - 1); } else { lunarYear = yy + 1; b11 = month11(yy + 1); }
    var day = dayNumber - monthStart + 1, diff = Math.floor((monthStart - a11) / 29), leap = false, month = diff + 11;
    if (b11 - a11 > 365) {
      var ld = leapOffset(a11);
      if (diff >= ld) { month = diff + 10; if (diff === ld) leap = true; }
    }
    if (month > 12) month -= 12;
    if (month >= 11 && diff < 4) lunarYear -= 1;
    return {year: lunarYear, month: month, day: day, leap: leap};
  }

  // ---- Giờ: UTC+7 → giờ Bắc Kinh (UTC+8) mà lunar-javascript dùng ----
  function lunarAt(y, m, d, h, mi, s) {
    var dt = new Date(Date.UTC(y, m - 1, d, h + 1, mi, s));
    return Solar.fromYmdHms(dt.getUTCFullYear(), dt.getUTCMonth() + 1, dt.getUTCDate(), dt.getUTCHours(), dt.getUTCMinutes(), dt.getUTCSeconds()).getLunar();
  }
  function toVn(solar) {
    var dt = new Date(Date.UTC(solar.getYear(), solar.getMonth() - 1, solar.getDay(), solar.getHour() - 1, solar.getMinute(), solar.getSecond()));
    return dt.getUTCFullYear() + '-' + pad(dt.getUTCMonth() + 1) + '-' + pad(dt.getUTCDate()) + ' ' + pad(dt.getUTCHours()) + ':' + pad(dt.getUTCMinutes()) + ':' + pad(dt.getUTCSeconds());
  }

  // Trực và thần ngày theo CHI THÁNG TIẾT KHÍ chính xác (khác lunar-javascript dùng tháng âm).
  function officerOf(dayZhi, monthZhi) {
    var off = ZHI_ORDER.indexOf(dayZhi) - ZHI_ORDER.indexOf(monthZhi);
    if (off < 0) off += 12;
    return XING[LunarUtil.ZHI_XING[off + 1]];
  }
  function shenOf(zhiIndex, baseZhi) {
    var han = LunarUtil.TIAN_SHEN[(zhiIndex + LunarUtil.ZHI_TIAN_SHEN_OFFSET[baseZhi]) % 12 + 1];
    return {name: SHEN[han], han: han, auspicious: !!GOOD_SHEN[han]};
  }
  function layer(l, dayGz) {
    var mgz = l.getMonthInGanZhiExact();
    return {
      monthGanZhi: mgz,
      monthName: ganZhiVi(mgz),
      officer: officerOf(dayGz.charAt(1), mgz.charAt(1)),
      celestial: shenOf(ZHI_ORDER.indexOf(dayGz.charAt(1)), mgz.charAt(1)),
      yi: LunarUtil.getDayYi(mgz, dayGz),
      ji: LunarUtil.getDayJi(mgz, dayGz)
    };
  }
  function items(list) {
    var out = [];
    for (var i = 0; i < list.length; i++) {
      var han = list[i], label = YJ[han];
      out.push({han: han, label: label || han, translated: !!label, medical: !!MEDICAL[han]});
    }
    return out;
  }
  function parse(date) {
    var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(date || '');
    if (!m) throw new Error('Ngày không tồn tại hoặc ngoài khoảng 1900–2100.');
    var y = +m[1], mo = +m[2], d = +m[3], dt = new Date(Date.UTC(y, mo - 1, d));
    if (y < 1900 || y > 2100 || dt.getUTCMonth() !== mo - 1 || dt.getUTCDate() !== d) throw new Error('Ngày không tồn tại hoặc ngoài khoảng 1900–2100.');
    return [y, mo, d];
  }
  function brief(y, m, d) {
    var l = lunarAt(y, m, d, 12, 0, 0), dayGz = l.getDayInGanZhi(), base = layer(l, dayGz);
    return {
      date: y + '-' + pad(m) + '-' + pad(d),
      lunar: lunarVN(d, m, y),
      dayGanZhi: dayGz,
      dayName: ganZhiVi(dayGz),
      monthGanZhi: base.monthGanZhi,
      monthName: base.monthName,
      yearName: ganZhiVi(l.getYearInGanZhiExact()), // năm theo Lập xuân, cùng mốc 12:00
      celestial: base.celestial,
      officer: base.officer,
      yi: base.yi,
      ji: base.ji,
      _l: l
    };
  }
  function full(y, m, d) {
    var b = brief(y, m, d), l = b._l;
    delete b._l;
    b.ruleset = RULESET;
    b.calendarRuleset = CAL_RULESET;
    b.referenceTime = '12:00 UTC+7';
    b.yiItems = items(b.yi);
    b.jiItems = items(b.ji);
    b.mansion = XIU[l.getXiu()];
    var prev = l.getPrevJieQi();
    b.term = {name: TERM[prev.getName()] || TERM[TERM_KEY[prev.getName()]], since: toVn(prev.getSolar())};
    // Tiết (đổi tháng) rơi vào trong ngày, theo giờ UTC+7.
    b.transitions = [];
    var table = l.getJieQiTable(), key = b.date;
    for (var k in table) {
      var name = k;
      // Server chỉ ghi các khoá tên Hán của bảng tiết khí; khoá viết hoa (tiết khí năm kề,
      // vd DONG_ZHI) bị bỏ qua — khớp fixture 2026-12-22 (Đông chí không có mốc chuyển).
      if (!TERM[name]) continue;
      var at = toVn(table[k]);
      if (at.slice(0, 10) !== key) continue;
      var p = at.slice(11).split(':'), hh = +p[0], mi = +p[1], ss = +p[2];
      var bt = new Date(Date.UTC(y, m - 1, d, hh, mi, ss - 1));
      var beforeAt = key + ' ' + pad(bt.getUTCHours()) + ':' + pad(bt.getUTCMinutes()) + ':' + pad(bt.getUTCSeconds());
      var lb = layer(lunarAt(y, m, d, bt.getUTCHours(), bt.getUTCMinutes(), bt.getUTCSeconds()), b.dayGanZhi);
      var la = layer(lunarAt(y, m, d, hh, mi, ss), b.dayGanZhi);
      b.transitions.push({name: TERM[name], at: at, han: name,
        before: {at: beforeAt, monthName: lb.monthName, officer: lb.officer, celestial: lb.celestial, yi: lb.yi, ji: lb.ji},
        after: {at: at, monthName: la.monthName, officer: la.officer, celestial: la.celestial, yi: la.yi, ji: la.ji}});
    }
    var hours = [], dz = ZHI_ORDER.indexOf(b.dayGanZhi.charAt(1));
    for (var i = 0; i < 12; i++) {
      var start = i === 0 ? 0 : 2 * i - 1, end = i === 0 ? 0 : 2 * i;
      var sh = LunarUtil.TIAN_SHEN[(i + LunarUtil.ZHI_TIAN_SHEN_OFFSET[ZHI_ORDER.charAt(dz)]) % 12 + 1];
      hours.push({branch: ZHI_VI[i], range: pad(start) + ':00–' + pad(end) + ':59', name: SHEN[sh], han: sh, auspicious: !!GOOD_SHEN[sh]});
    }
    b.hours = hours;
    b.directions = {joy: DIR[l.getPositionXiDesc()] || l.getPositionXiDesc(), wealth: DIR[l.getPositionCaiDesc()] || l.getPositionCaiDesc()};
    b.convention = CONVENTION;
    return b;
  }
  function compute(date) {
    var p = parse(date), y = p[0], m = p[1], d = p[2];
    var day = full(y, m, d), days = [], n = new Date(Date.UTC(y, m, 0)).getUTCDate();
    for (var i = 1; i <= n; i++) { var x = brief(y, m, i); delete x._l; days.push(x); }
    return {ruleset: RULESET, day: day, days: days};
  }
  // Tứ trụ cho lớp đối chiếu riêng (calendar-personal.js cần thiên can/địa chi 4 trụ).
  // Giờ sinh dùng thẳng giờ đồng hồ UTC+7 (khớp tuvi_fixtures/chart_*.json của /api/chart);
  // giờ 23 chưa hỗ trợ như web. Trụ ngày theo sect 2.
  function pillars(y, m, d, h, mi) {
    if (h > 22) throw new Error('23 — chưa hỗ trợ quy tắc đổi ngày');
    var ec = Solar.fromYmdHms(y, m, d, h, mi, 0).getLunar().getEightChar();
    ec.setSect(2);
    var gz = {year: ec.getYear(), month: ec.getMonth(), day: ec.getDay(), hour: ec.getTime()}, out = {};
    for (var k in gz) out[k] = {stem: gz[k].charAt(0), branch: gz[k].charAt(1), ganZhi: gz[k]};
    return out;
  }
  return {
    compute: compute,
    pillars: function (y, m, d, h, mi) {
      try { return JSON.stringify(pillars(y, m, d, h, mi)); } catch (e) { return JSON.stringify({error: String(e && e.message || e)}); }
    },
    forDate: function (date) {
      try { return JSON.stringify(compute(date)); } catch (e) { return JSON.stringify({error: String(e && e.message || e)}); }
    }
  };
})();
