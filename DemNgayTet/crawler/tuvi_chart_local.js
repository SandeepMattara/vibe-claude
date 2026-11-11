// Tính lá số NGAY TRÊN MÁY, trả JSON cùng cấu trúc với POST /api/chart của tuvi-ai-three.vercel.app.
// Dùng đúng hai thư viện mà server ghi trong `ruleset`: iztro 2.6.5 (globalThis.iztro) và
// lunar-javascript 1.7.7 (globalThis.Solar/Lunar), cộng bộ đổi lịch âm Việt Nam UTC+7 (Hồ Ngọc Đức).
// Lớp này chỉ sắp xếp lại dữ liệu thư viện trả ra; được đối chiếu với API thật bằng
// crawler/tuvi_chart_verify.py. Mã `checksum` của server dùng thuật toán băm không công bố nên ở đây
// là mã băm cục bộ (SHA-256 của dữ liệu lá số), không trùng mã trên web.
const G = globalThis;
const RULESET = 'TVAI-R3-VNUTC7-IZTRO2.6.5-TVAI1-LUNAR1.7.7-SECT2';
const BRANCHES = ['Tý','Sửu','Dần','Mão','Thìn','Tỵ','Ngọ','Mùi','Thân','Dậu','Tuất','Hợi'];
const POSITION = {'Tý':[3,2],'Sửu':[3,1],'Dần':[3,0],'Mão':[2,0],'Thìn':[1,0],'Tỵ':[0,0],'Ngọ':[0,1],'Mùi':[0,2],'Thân':[0,3],'Dậu':[1,3],'Tuất':[2,3],'Hợi':[3,3]};
const pad = n => String(n).padStart(2, '0');
const fail = m => { const e = Error(m); e.status = 422; throw e; };

// ---- Lịch âm Việt Nam (thuật toán Hồ Ngọc Đức, múi giờ +7) ----
const TZ = 7, INT = Math.floor;
function jdFromDate(d, m, y) { const a = INT((14 - m) / 12), yy = y + 4800 - a, mm = m + 12 * a - 3; let jd = d + INT((153 * mm + 2) / 5) + 365 * yy + INT(yy / 4) - INT(yy / 100) + INT(yy / 400) - 32045; if (jd < 2299161) jd = d + INT((153 * mm + 2) / 5) + 365 * yy + INT(yy / 4) - 32083; return jd; }
function jdToDate(jd) { let a, b, c; if (jd > 2299160) { a = jd + 32044; b = INT((4 * a + 3) / 146097); c = a - INT(b * 146097 / 4); } else { b = 0; c = jd + 32082; } const d = INT((4 * c + 3) / 1461), e = c - INT(1461 * d / 4), m = INT((5 * e + 2) / 153); return [e - INT((153 * m + 2) / 5) + 1, m + 3 - 12 * INT(m / 10), b * 100 + d - 4800 + INT(m / 10)]; }
function newMoon(k) { const T = k / 1236.85, T2 = T * T, T3 = T2 * T, dr = Math.PI / 180; let Jd1 = 2415020.75933 + 29.53058868 * k + 0.0001178 * T2 - 0.000000155 * T3; Jd1 += 0.00033 * Math.sin((166.56 + 132.87 * T - 0.009173 * T2) * dr); const M = 359.2242 + 29.10535608 * k - 0.0000333 * T2 - 0.00000347 * T3, Mpr = 306.0253 + 385.81691806 * k + 0.0107306 * T2 + 0.00001236 * T3, F = 21.2964 + 390.67050646 * k - 0.0016528 * T2 - 0.00000239 * T3; let C1 = (0.1734 - 0.000393 * T) * Math.sin(M * dr) + 0.0021 * Math.sin(2 * dr * M); C1 = C1 - 0.4068 * Math.sin(Mpr * dr) + 0.0161 * Math.sin(dr * 2 * Mpr); C1 = C1 - 0.0004 * Math.sin(dr * 3 * Mpr); C1 = C1 + 0.0104 * Math.sin(dr * 2 * F) - 0.0051 * Math.sin(dr * (M + Mpr)); C1 = C1 - 0.0074 * Math.sin(dr * (M - Mpr)) + 0.0004 * Math.sin(dr * (2 * F + M)); C1 = C1 - 0.0004 * Math.sin(dr * (2 * F - M)) - 0.0006 * Math.sin(dr * (2 * F + Mpr)); C1 = C1 + 0.0010 * Math.sin(dr * (2 * F - Mpr)) + 0.0005 * Math.sin(dr * (2 * Mpr + M)); const deltat = T < -11 ? 0.001 + 0.000839 * T + 0.0002261 * T2 - 0.00000845 * T3 - 0.000000081 * T * T3 : -0.000278 + 0.000265 * T + 0.000262 * T2; return Jd1 + C1 - deltat; }
function sunLong(jdn) { const T = (jdn - 2451545.0) / 36525, T2 = T * T, dr = Math.PI / 180, M = 357.52910 + 35999.05030 * T - 0.0001559 * T2 - 0.00000048 * T * T2, L0 = 280.46645 + 36000.76983 * T + 0.0003032 * T2; let DL = (1.914600 - 0.004817 * T - 0.000014 * T2) * Math.sin(dr * M); DL += (0.019993 - 0.000101 * T) * Math.sin(dr * 2 * M) + 0.000290 * Math.sin(dr * 3 * M); let L = (L0 + DL) * dr; L -= Math.PI * 2 * INT(L / (Math.PI * 2)); return L; }
const nmDay = k => INT(newMoon(k) + 0.5 + TZ / 24), slDay = jd => INT(sunLong(jd - 0.5 - TZ / 24) / Math.PI * 6);
function month11(y) { const off = jdFromDate(31, 12, y) - 2415021, k = INT(off / 29.530588853); let nm = nmDay(k); if (slDay(nm) >= 9) nm = nmDay(k - 1); return nm; }
function leapOffset(a11) { const k = INT((a11 - 2415021.076998695) / 29.530588853 + 0.5); let last, i = 1, arc = slDay(nmDay(k + i)); do { last = arc; i++; arc = slDay(nmDay(k + i)); } while (arc !== last && i < 14); return i - 1; }
function solarToLunar(d, m, y) { const dn = jdFromDate(d, m, y), k = INT((dn - 2415021.076998695) / 29.530588853); let ms = nmDay(k + 1); if (ms > dn) ms = nmDay(k); let a11 = month11(y), b11 = a11, ly; if (a11 >= ms) { ly = y; a11 = month11(y - 1); } else { ly = y + 1; b11 = month11(y + 1); } const ld = dn - ms + 1, diff = INT((ms - a11) / 29); let leap = false, lm = diff + 11; if (b11 - a11 > 365) { const lmd = leapOffset(a11); if (diff >= lmd) { lm = diff + 10; if (diff === lmd) leap = true; } } if (lm > 12) lm -= 12; if (lm >= 11 && diff < 4) ly -= 1; return { year: ly, month: lm, day: ld, leap }; }
function lunarToSolar(ld, lm, ly, leap) { let a11, b11; if (lm < 11) { a11 = month11(ly - 1); b11 = month11(ly); } else { a11 = month11(ly); b11 = month11(ly + 1); } const k = INT(0.5 + (a11 - 2415021.076998695) / 29.530588853); let off = lm - 11; if (off < 0) off += 12; if (b11 - a11 > 365) { const lo = leapOffset(a11); let lmo = lo - 2; if (lmo < 0) lmo += 12; if (leap && lm !== lmo) return null; if (leap || off >= lo) off += 1; } else if (leap) return null; const ms = nmDay(k + off), next = nmDay(k + off + 1); if (ld > next - ms) return null; return jdToDate(ms + ld - 1); }

// Móc lịch Việt Nam cho iztro (xem IZTRO_HOOKS trong tuvi_bundle.py).
const parseYmd = s => String(s).split(/[-/ ]/).map(Number);
const vnSolar2Lunar = str => { const [y, m, d] = parseYmd(str); const l = solarToLunar(d, m, y); return { lunarYear: l.year, lunarMonth: l.month, lunarDay: l.day, isLeap: l.leap, toString: () => `${l.year}-${l.month}-${l.day}` }; };
const vnLunar2Solar = (str, leap) => { const [y, m, d] = parseYmd(str); let s = lunarToSolar(d, m, y, !!leap); if (!s && leap) s = lunarToSolar(d, m, y, false); if (!s) return null; return { solarYear: s[2], solarMonth: s[1], solarDay: s[0], toString: () => `${s[2]}-${s[1]}-${s[0]}` }; };

// Can Chi năm/tháng "normal" của iztro tính theo năm/tháng âm Việt Nam (thay cho lịch Trung Quốc).
const HS = ['甲','乙','丙','丁','戊','己','庚','辛','壬','癸'], EB = ['子','丑','寅','卯','辰','巳','午','未','申','酉','戌','亥'];
const TIGER = ['丙','戊','庚','壬','甲','丙','戊','庚','壬','甲'], MEB = ['寅','卯','辰','巳','午','未','申','酉','戌','亥','子','丑'];
const vnGanZhi = (dateStr, ti, opt, yearly, monthly) => {
  const [y, m, d] = parseYmd(dateStr), l = solarToLunar(d, m, y);
  let Y = yearly, M = monthly;
  if (opt && opt.year === 'normal') Y = [HS[((l.year - 4) % 10 + 10) % 10], EB[((l.year - 4) % 12 + 12) % 12]];
  if (!opt || opt.month !== 'exact') { const a = l.leap && l.day > 15 ? 1 : 0; M = [HS[(HS.indexOf(TIGER[HS.indexOf(Y[0])]) + l.month - 1 + a) % 10], MEB[(l.month - 1 + a) % 12]]; }
  return [Y, M];
};

// ---- SHA-256 gọn để tạo mã đối chiếu cục bộ ----
function sha256Hex(str) { const bytes = unescape(encodeURIComponent(str)).split('').map(c => c.charCodeAt(0)); const K = []; const H = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]; let n = 2, c = 0; while (c < 64) { let p = true; for (let i = 2; i * i <= n; i++) if (n % i === 0) { p = false; break; } if (p) { K.push((Math.pow(n, 1 / 3) % 1) * 4294967296 | 0); c++; } n++; } const l = bytes.length * 8; bytes.push(0x80); while (bytes.length % 64 !== 56) bytes.push(0); for (let i = 7; i >= 0; i--) bytes.push(i >= 4 ? 0 : (l >>> (i * 8)) & 255); const r = (x, s) => (x >>> s) | (x << (32 - s)); for (let o = 0; o < bytes.length; o += 64) { const w = []; for (let i = 0; i < 64; i++) { if (i < 16) w[i] = (bytes[o + 4 * i] << 24) | (bytes[o + 4 * i + 1] << 16) | (bytes[o + 4 * i + 2] << 8) | bytes[o + 4 * i + 3]; else { const s0 = r(w[i - 15], 7) ^ r(w[i - 15], 18) ^ (w[i - 15] >>> 3), s1 = r(w[i - 2], 17) ^ r(w[i - 2], 19) ^ (w[i - 2] >>> 10); w[i] = (w[i - 16] + s0 + w[i - 7] + s1) | 0; } } let [a, b, cc, d, e, f, g, h] = H; for (let i = 0; i < 64; i++) { const t1 = (h + (r(e, 6) ^ r(e, 11) ^ r(e, 25)) + ((e & f) ^ (~e & g)) + K[i] + w[i]) | 0, t2 = ((r(a, 2) ^ r(a, 13) ^ r(a, 22)) + ((a & b) ^ (a & cc) ^ (b & cc))) | 0; h = g; g = f; f = e; e = (d + t1) | 0; d = cc; cc = b; b = a; a = (t1 + t2) | 0; } H[0] = (H[0] + a) | 0; H[1] = (H[1] + b) | 0; H[2] = (H[2] + cc) | 0; H[3] = (H[3] + d) | 0; H[4] = (H[4] + e) | 0; H[5] = (H[5] + f) | 0; H[6] = (H[6] + g) | 0; H[7] = (H[7] + h) | 0; } return H.map(x => (x >>> 0).toString(16).padStart(8, '0')).join(''); }

// ---- Ánh xạ dữ liệu thư viện ----
const timeIndexOf = h => h === 0 ? 0 : INT((h + 1) / 2);
const star = s => ({ name: s.name, type: s.type, brightness: s.brightness || '', mutagen: s.mutagen || '', scope: s.scope });
// Lá số dựng theo NGÀY ÂM Việt Nam qua iztro.byLunar (iztro tự đổi về dương lịch Trung Quốc rồi an
// sao, nên cung/sao theo đúng ngày âm VN). Khi ngày âm VN không tồn tại trong lịch Trung Quốc, iztro
// báo "invalid lunar date"; lúc đó bật móc lịch VN (IZTRO_HOOKS) và dựng theo ngày dương thật.
function astrolabe(lunar, solarStr, ti, gender, algorithm) {
  const z = G.iztro.astro, g = gender === 'male' ? '男' : '女';
  if (z.config) z.config({ algorithm: algorithm || 'default' });
  try {
    try { return z.byLunar(`${lunar.year}-${lunar.month}-${lunar.day}`, ti, g, lunar.leap, true, 'vi-VN'); }
    catch (e) {
      G.__tvaiSolar2Lunar = vnSolar2Lunar; G.__tvaiLunar2Solar = vnLunar2Solar; G.__tvaiGanZhi = vnGanZhi;
      try { return z.bySolar(solarStr, ti, g, true, 'vi-VN'); } finally { G.__tvaiSolar2Lunar = G.__tvaiLunar2Solar = G.__tvaiGanZhi = null; }
    }
  } finally { if (z.config) z.config({ algorithm: 'default' }); }
}
function palaceOut(p) {
  const stars = [];
  for (const g of ['majorStars', 'minorStars', 'adjectiveStars']) for (const s of p[g] || []) stars.push({ ...star(s), group: g });
  return { name: p.name, branch: p.earthlyBranch, stem: p.heavenlyStem, isBodyPalace: p.isBodyPalace, isOriginalPalace: p.isOriginalPalace, decadal: p.decadal, position: POSITION[p.earthlyBranch].slice(), stars };
}
function compareSchools(a, b) {
  const pick = p => ({ main: p.majorStars.map(s => s.name).sort(), minor: p.minorStars.map(s => s.name).sort(), extra: p.adjectiveStars.map(s => s.name).sort(), transforms: [...p.majorStars, ...p.minorStars].filter(s => s.mutagen).map(s => [s.name, s.mutagen]).sort((p, q) => p[0].localeCompare(q[0], 'vi')) });
  const differences = [];
  // Server ghép cung hai trường phái theo tên chi đã bỏ dấu, nên "Tỵ" và "Tý" cùng khoá "ty" và
  // cung Tý (đứng sau) đè lên: cung Tỵ bị so với cung Tý. Giữ y như vậy để kết quả trùng web.
  const key = s => String(s).normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/gi, 'd').toLowerCase();
  const byKey = {}; for (const p of b.palaces) byKey[key(p.earthlyBranch)] = p;
  for (const pa of a.palaces) {
    const pb = byKey[key(pa.earthlyBranch)], x = pick(pa), y = pick(pb);
    const categories = ['main', 'minor', 'extra', 'transforms'].filter(k => JSON.stringify(x[k]) !== JSON.stringify(y[k]));
    if (pa.name !== pb.name && !categories.length) categories.push('palace');
    if (categories.length) differences.push({ branch: pa.earthlyBranch, defaultPalace: pa.name, zhongzhouPalace: pb.name, categories, default: x, zhongzhou: y });
  }
  return { total: 12, matchingPalaces: 12 - differences.length, differentPalaces: differences.length, differences, note: 'Cùng một thư viện iztro nhưng hai cấu hình an sao khác nhau; đây là đối chiếu trường phái, KHÔNG phải kiểm toán độc lập hay chứng minh dự đoán đúng.' };
}
const ymd = s => `${s.getYear()}-${pad(s.getMonth())}-${pad(s.getDay())}`;
// shift=1: đổi giờ Việt Nam sang giờ Bắc Kinh (UTC+8) mà lunar-javascript dùng cho tiết khí.
function eightChar(y, m, d, h, mi, shift) { const ec = G.Solar.fromYmdHms(y, m, d, h, mi, 0).nextHour(shift || 0).getLunar().getEightChar(); ec.setSect(2); return ec; }
// Khởi vận: đúng công thức Yun.getYun của lunar-javascript, nhưng mốc tiết (Tiết) đổi về giờ Việt Nam
// (UTC+8 − 1 giờ) còn giờ sinh giữ giờ Việt Nam — như server "tiết khí UTC+7".
function yunVN(ec, ecUtc8, gender, sect) {
  const yun = ec.getYun(gender, sect), lunar = ec.getLunar(), lunar8 = ecUtc8.getLunar(), forward = yun.isForward();
  const current = lunar.getSolar(), prev = lunar8.getPrevJie().getSolar().nextHour(-1), next = lunar8.getNextJie().getSolar().nextHour(-1);
  const start = forward ? current : prev, end = forward ? next : current;
  let year, month, day, hour = 0;
  if (sect === 2) {
    let minutes = end.subtractMinute(start);
    year = INT(minutes / 4320); minutes -= year * 4320; month = INT(minutes / 360); minutes -= month * 360; day = INT(minutes / 12); minutes -= day * 12; hour = minutes * 2;
  } else {
    const zhi = s => s.getHour() === 23 ? 11 : G.LunarUtil.getTimeZhiIndex(s.toYmdHms().substring(11, 16));
    let hourDiff = zhi(end) - zhi(start), dayDiff = end.subtract(start);
    if (hourDiff < 0) { hourDiff += 12; dayDiff--; }
    const monthDiff = INT(hourDiff * 10 / 30);
    month = dayDiff * 4 + monthDiff; day = hourDiff * 10 - monthDiff * 30; year = INT(month / 12); month -= year * 12;
  }
  Object.assign(yun._p, { startYear: year, startMonth: month, startDay: day, startHour: hour });
  return yun;
}
function bazi(sd, b) {
  const ec = eightChar(sd[2], sd[1], sd[0], b.hour, b.minute), ecUtc8 = eightChar(sd[2], sd[1], sd[0], b.hour, b.minute, 1);
  const col = (k, K) => ({ stem: ec['get' + K + 'Gan'](), branch: ec['get' + K + 'Zhi'](), ganZhi: ec['get' + K](), element: ec['get' + K + 'WuXing'](), tenGod: k === 'day' ? '日主' : ec['get' + K + 'ShiShenGan'](), hiddenStems: ec['get' + K + 'HideGan'](), hiddenGods: ec['get' + K + 'ShiShenZhi'](), naYin: ec['get' + K + 'NaYin']() });
  const startMethods = [1, 2].map(sect => { try { const yun = yunVN(ec, ecUtc8, b.gender === 'male' ? 1 : 0, sect); return { sect, direction: yun.isForward() ? 'thuận' : 'nghịch', startAfter: { years: yun.getStartYear(), months: yun.getStartMonth(), days: yun.getStartDay(), hours: yun.getStartHour ? yun.getStartHour() : 0 }, startDate: ymd(yun.getStartSolar()), periods: yun.getDaYun().map(p => ({ index: p.getIndex(), startYear: p.getStartYear(), endYear: p.getEndYear(), startAge: p.getStartAge(), endAge: p.getEndAge(), ganZhi: p.getGanZhi() })) }; } catch (e) { return { sect, error: String(e.message || e) }; } });
  return { pillars: { year: col('year', 'Year'), month: col('month', 'Month'), day: col('day', 'Day'), hour: col('hour', 'Time') }, taiYuan: ec.getTaiYuan(), mingGong: ec.getMingGong(), shenGong: ec.getShenGong(), source: 'lunar-javascript 1.7.7', sect: 2, luck: { startMethods, schoolNote: 'Bát Tự: phái 1 quy đổi ngày/giờ, phái 2 quy đổi phút. Kỳ Đại vận lấy trực tiếp từ getYun và getDaYun. Tuổi ở đây là nhãn quy ước của thư viện, không phải dự đoán tuổi thọ.' } };
}
const VNI_SCOPE = { decadal: 'decadal', yearly: 'yearly', monthly: 'monthly', daily: 'daily' };
function horoscope(a, date, ti) {
  const [fy, fm, fd] = date.split('-').map(Number);
  const h = a.horoscope(`${fy}-${fm}-${fd}`, ti), lun = solarToLunar(fd, fm, fy);
  const scopes = {};
  for (const key of Object.keys(VNI_SCOPE)) {
    const s = h[key]; const natal = a.palaces[s.index];
    scopes[key] = { index: s.index, name: s.name, heavenlyStem: s.heavenlyStem, earthlyBranch: s.earthlyBranch, natalPalace: natal ? { name: natal.name, branch: natal.earthlyBranch, stem: natal.heavenlyStem } : null, palaceNames: s.palaceNames, mutagen: s.mutagen, transitStars: (s.stars || []).map((list, index) => ({ index, natalPalace: a.palaces[index].name, stars: list.map(star) })).filter(x => x.stars.length) };
  }
  const ec = eightChar(fy, fm, fd, 12, 0);
  return { solarDate: `${fy}-${fm}-${fd}`, lunarDate: `${pad(lun.day)}/${pad(lun.month)}/${lun.year}${lun.leap ? ' (nhuận)' : ''}`, age: { nominalAge: h.age.nominalAge, index: h.age.index }, scopes, source: 'iztro 2.6.5 / horoscope(date, timeIndex)', note: 'Mỗi scope là dữ liệu của riêng kỳ vận; không đổi lá số gốc.', baziYear: { date, yearGanZhi: ec.getYear(), monthGanZhi: ec.getMonth(), dayGanZhi: ec.getDay(), note: 'Can Chi theo tiết khí UTC+7, sect 2, lúc 12:00 ngày dương lịch đã chọn; không đại diện mọi giờ trong ngày chuyển tiết.' } };
}

export function makeChart(b) {
  if (!b || typeof b !== 'object') fail('Thiếu thông tin sinh.');
  const calendar = b.calendar === 'lunar' ? 'lunar' : b.calendar === 'solar' ? 'solar' : fail('Loại lịch không hợp lệ.');
  const gender = b.gender === 'male' || b.gender === 'female' ? b.gender : fail('Giới tính không hợp lệ.');
  const n = k => (Number.isInteger(b[k]) ? b[k] : fail('Ngày giờ sinh không hợp lệ.'));
  const year = n('year'), month = n('month'), day = n('day'), hour = n('hour'), minute = n('minute'), leapMonth = b.leapMonth === true;
  if (year < 1900 || year > 2100 || month < 1 || month > 12 || day < 1 || day > 31 || hour < 0 || hour > 23 || minute < 0 || minute > 59) fail('Ngày giờ sinh nằm ngoài phạm vi hỗ trợ.');
  if (hour === 23) fail('Giờ Tý 23:00 đang cần xác nhận quy tắc đổi ngày, không tự suy đoán.');
  let sd, lunar;
  if (calendar === 'solar') {
    sd = [day, month, year];
    const back = jdToDate(jdFromDate(day, month, year));
    if (back[0] !== day || back[1] !== month) fail('Ngày dương lịch không tồn tại.');
    lunar = solarToLunar(day, month, year);
  } else {
    sd = lunarToSolar(day, month, year, leapMonth);
    if (!sd) fail('Không đổi được ngày sinh theo lịch Việt Nam UTC+7: Ngày âm hoặc tháng nhuận không tồn tại theo lịch UTC+7.');
    lunar = { year, month, day, leap: leapMonth };
  }
  const ti = timeIndexOf(hour), solarDate = `${sd[2]}-${pad(sd[1])}-${pad(sd[0])}`;
  const sStr = `${sd[2]}-${sd[1]}-${sd[0]}`, a = astrolabe(lunar, sStr, ti, gender), z = astrolabe(lunar, sStr, ti, gender, 'zhongzhou');
  const palaces = a.palaces.map(palaceOut).sort((p, q) => p.position[0] - q.position[0] || p.position[1] - q.position[1]);
  const ziwei = { palaces, gender: a.gender, solarDate, lunarDate: a.lunarDate, earthlyBranchOfBodyPalace: a.earthlyBranchOfBodyPalace, earthlyBranchOfSoulPalace: a.earthlyBranchOfSoulPalace, fiveElementsClass: a.fiveElementsClass, soul: a.soul, body: a.body, source: 'iztro 2.6.5 / TVAI Vietnamese calendar adapter 1', school: 'iztro default / TVAI-R3, lịch âm Việt Nam UTC+7' };
  const birth = { year, month, day, hour, minute, date: `${year}-${pad(month)}-${pad(day)}`, gender, calendar, leapMonth, timezone: 'UTC+7 cố định (quy ước; chưa hiệu chỉnh múi giờ lịch sử)', branchIndex: ti % 12, baziSect: 2, solarDate, lunarDate: `${pad(lunar.day)}/${pad(lunar.month)}/${lunar.year}${lunar.leap ? ' (nhuận)' : ''}`, lunarComponents: { year: lunar.year, month: lunar.month, day: lunar.day, leap: lunar.leap } };
  const bz = bazi(sd, { hour, minute, gender });
  const out = {
    ruleset: RULESET, checksum: '',
    calendarConvention: { id: 'VN-UTC7-IZTRO-HALF-LEAP', offsetHours: 7, leapMonthRule: 'Nửa đầu tháng nhuận giữ tháng gốc, từ ngày 16 tính sang tháng tiếp theo (quy ước iztro đã chọn).', classicalVariant: 'Đoạn An thân mệnh ở Toàn Thư II ghi cách tính tháng nhuận sang tháng kế; đây là khác biệt trường phái, không công bố hai cách là một.' },
    validation: { status: 'partial', calendar: 'fixed-UTC+7', classicalEditionVerified: false, independentExpertReviewed: false, scope: 'Kiểm tra kỹ thuật theo quy ước đã công bố; chưa chứng nhận luận đoán đúng đời người.' },
    birth, ziwei, bazi: bz,
    schoolComparison: { methods: [{ id: 'default', label: 'Thông dụng (iztro mặc định)', algorithm: 'default', usedForPrimaryChart: true }, { id: 'zhongzhou', label: 'Trung Châu (iztro)', algorithm: 'zhongzhou', usedForPrimaryChart: false }], source: 'https://iztro.com/vi_VN/posts/config-n-plugin', comparison: compareSchools(a, z) },
    horoscope: null,
    sourceLinks: { ziwei: 'https://iztro.com/vi_VN/posts/config-n-plugin', horoscope: 'https://iztro.com/vi_VN/posts/horoscope', bazi: 'https://6tail.cn/calendar/lunar.bazi.html', school: 'https://iztro.com/vi_VN/posts/astrolabe' },
    notice: 'Lá số được tính theo quy tắc thư viện; luận giải chỉ mang tính tham khảo văn hóa, không phải dự báo khoa học.',
  };
  // Mã đối chiếu cục bộ: cùng thông tin sinh + cùng bộ quy tắc => cùng mã (không phụ thuộc ngày tra vận).
  out.checksum = 'L' + sha256Hex(JSON.stringify([RULESET, birth, ziwei, bz.pillars])).slice(0, 19).toUpperCase();
  if (b.forecastDate) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(b.forecastDate)) fail('Ngày vận hạn không hợp lệ.');
    try { out.horoscope = horoscope(a, b.forecastDate, ti); } catch (e) { out.horoscope = { error: 'Không tính được vận hạn: ' + (e.message || e) }; }
  }
  return out;
}
