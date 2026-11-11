// Kiểm thử bundle bằng jsc của macOS (cùng JavaScriptCore với iOS).
//   jsc tuvi_engine_test.js -- <tuvi_engine.js> <chart.json> <chart_forecast.json> <chart2.json>
const [bundle, chartPath, forecastPath, chart2Path, ...morePaths] = arguments;
load(bundle);
let failed = 0, total = 0;
const J = p => JSON.parse(readFile(p));
const need = (c, m) => { if (!c) throw Error(m); };
const size = v => JSON.stringify(v).length;
function run(label, name, args, check) {
  const t = Date.now();
  total++;
  let value;
  try {
    const out = JSON.parse(TuviEngine.call(name, JSON.stringify(args)));
    if (!out.ok) throw Error(out.error);
    value = out.value;
    const note = check ? check(value) : size(value) + ' ký tự JSON';
    print('OK   ' + label.padEnd(26) + String(Date.now() - t).padStart(5) + 'ms  ' + note);
  } catch (e) { failed++; print('FAIL ' + label.padEnd(26) + String(Date.now() - t).padStart(5) + 'ms  ' + e.message); }
  return value;
}
const result = J(chartPath), fc = J(forecastPath), result2 = J(chart2Path);
result.birth.name = 'Người thử'; result.birth.birthplace = 'Bình Dương';

const meta = run('meta', 'meta', {}, v => { need(Object.keys(v.topics).length === 15, 'topics'); need(Object.keys(v.relationships).length > 3, 'relationships'); return Object.keys(v.topics).length + ' chủ đề, ' + Object.keys(v.relationships).length + ' quan hệ'; });

const auto = {};
for (const r of [result, result2]) for (const topic of meta.allKeys) {
  const v = run('reading ' + topic + (r === result2 ? ' #2' : ''), 'reading', { result: r, topic, referenceYear: 2026 }, v => {
    need(v.reading.readerSections.length > 0, 'readerSections rỗng');
    need(v.text.length > 400, 'text quá ngắn');
    for (const s of v.reading.readerSections) { need(s.title && s.paragraphs.length, 'mục thiếu tiêu đề/đoạn: ' + s.id); for (const p of s.paragraphs) need(typeof p === 'string' && !/undefined|\[object|NaN/.test(p), 'đoạn hỏng: ' + String(p).slice(0, 80)); }
    return v.reading.readerSections.length + ' mục đọc, ' + v.options.length + ' lựa chọn, ' + v.text.length + ' ký tự, gốc ' + v.reading.sections.length + '+' + v.reading.analysis.length + '+' + v.reading.technical.length;
  });
  if (v && r === result) auto[v.key] = v.text;
}
// Chọn từng cung / từng chủ đề Bát Tự.
const pal = run('reading allpalaces/Phu Thê', 'reading', { result, topic: 'allpalaces', selected: 'Phu Thê' }, v => { need(v.selected === 'Phu Thê', 'selected'); return v.reading.title + ' · ' + v.text.length + ' ký tự'; });
const bz = run('reading bazi (mặc định)', 'reading', { result, topic: 'bazi' }, v => { need(v.options.length >= 10, 'ít chủ đề Bát Tự'); return v.options.length + ' chủ đề: ' + v.options.slice(0, 3).map(o => o.label).join(' | '); });
if (bz) for (const o of bz.options) run('  bazi/' + o.id, 'reading', { result, topic: 'bazi', selected: o.id }, v => { need(v.reading.readerSections.length, 'rỗng'); return v.reading.title.slice(0, 40) + ' · ' + v.text.length; });
for (const p of result.ziwei.palaces) run('  cung/' + p.name, 'reading', { result, topic: 'allpalaces', selected: p.name }, v => { need(v.reading.readerSections.length, 'rỗng'); return String(v.text.length); });

// Các lá số mẫu khác (âm lịch nhuận, giờ 0, giờ 22…): mọi chủ đề phải ra bài đọc.
for (const path of morePaths) { const r = J(path); let n = 0, chars = 0; run('fixture ' + path.split('/').pop(), 'meta', {}, () => { for (const topic of meta.allKeys) { const out = JSON.parse(TuviEngine.call('reading', JSON.stringify({ result: r, topic }))); if (!out.ok) throw Error(topic + ': ' + out.error); need(out.value.reading.readerSections.length, topic + ' rỗng'); need(!/undefined|\[object|NaN/.test(out.value.text), topic + ' có giá trị hỏng'); n++; chars += out.value.text.length; } const rep = JSON.parse(TuviEngine.call('reportText', JSON.stringify({ result: r }))); if (!rep.ok) throw Error('reportText: ' + rep.error); return n + ' chủ đề, ' + chars + ' ký tự; báo cáo ' + rep.value.text.length; }); }

// Kỳ vận.
need(fc.horoscope && fc.horoscope.scopes, 'fixture thiếu horoscope');
need(fc.checksum === result.checksum, 'checksum lệch');
const fore = run('forecast overview', 'forecast', { result, details: fc.horoscope, topic: 'overview', date: '2026-11-15' }, v => { need(v.report.essay.scopes.length >= 3, 'essay'); need(v.trace.signals.length, 'trace'); return v.report.essay.title + ' · ' + v.report.essay.scopes.length + ' kỳ · ' + v.text.length + ' ký tự'; });
run('forecast bazi(scopeNote)', 'forecast', { result, details: fc.horoscope, topic: 'bazi', date: '2026-11-15' }, v => { need(v.report.scopeNote, 'scopeNote'); return v.report.scopeNote.slice(0, 50); });
run('forecast lỗi dữ liệu', 'forecast', { result, details: null, topic: 'overview' }, () => { throw Error('phải báo lỗi'); });
failed--; // dòng trên cố ý lỗi: kiểm tra cổng call không ném ngoại lệ ra ngoài
run('forecastPayload', 'forecastPayload', { birth: result.birth, date: '2026-11-15' }, v => { need(v.timezone === 'Asia/Ho_Chi_Minh' && v.year === 1990 && v.forecastDate, 'payload'); return JSON.stringify(v); });

// Bạn đời.
for (const r of [result, result2]) run('spouse' + (r === result2 ? ' #2' : ''), 'spouse', { result: r }, v => { need(v.context.branch && v.context.palace === 'Phu Thê', 'ctx'); need(!('prompt' in v), 'không được trả prompt'); return 'Phu Thê tại ' + v.context.branch + ' · ' + (v.context.majorLabels.join(' · ') || 'Vô chính diệu') + ' · ' + v.context.derivation.length + ' tượng nghĩa'; });

// Kết hợp hai lá số.
const ca = run('confirmedChart A', 'confirmedChart', { result }, v => { need(v.ziwei.palaces.length === 12, '12 cung'); return 'nguồn ' + v.source; });
const cb = run('confirmedChart B', 'confirmedChart', { result: result2 });
for (const rel of Object.keys(meta.relationships)) run('relationship ' + rel, 'relationship', { a: ca, b: cb, relationship: rel }, v => { need(v.report.sections.length > 1 && v.text.length > 500, 'ngắn'); return v.label + ' · ' + v.report.sections.length + ' mục · ' + v.text.length + ' ký tự'; });

// Xuất tệp.
run('reportText', 'reportText', { result, forecastInfo: fore && fore.report, autoReadings: auto, referenceYear: 2026 }, v => { need(v.text.startsWith('TỬ VI AI — LÁ SỐ VÀ LUẬN GIẢI') && v.text.includes('VẬN HẠN ĐÃ TRA') && !v.text.includes('PROMPT CHÂN DUNG') && !/chatgpt|prompt/i.test(v.text) && v.text.includes('ĐỐI CHIẾU TRƯỜNG PHÁI'), 'thiếu phần'); need(!/undefined/.test(v.text.replace(/"[^"]*"/g, '')), 'undefined trong báo cáo'); return v.fileStem + ' · ' + v.text.length + ' ký tự'; });
run('exportJson', 'exportJson', { result, referenceYear: 2026 }, v => { const d = JSON.parse(v.json); need(d.schema === 'tuvi-ai-report-v2' && Object.keys(d.readings).length === 15, 'schema'); need(!('spousePortraitPrompt' in d) && !('questionAnswers' in d), 'còn prompt'); return v.json.length + ' ký tự'; });
run('chartSvg', 'chartSvg', { result }, v => { need(v.svg.startsWith('<svg') && v.svg.endsWith('</svg>') && v.size.w === 1200, 'svg'); return v.size.w + '×' + v.size.h + ' · ' + v.svg.length + ' ký tự'; });
run('palaceContext', 'palaceContext', { result, position: result.ziwei.palaces[0].position.join(',') }, v => { need(v.length === 4 && v.every(x => x.palace), '4 cung'); return v.map(x => x.relation + ': ' + x.palace.name).join(' | '); });
run('topicPalace career', 'topicPalace', { result, topic: 'career' }, v => { need(v.name === 'Quan Lộc', v && v.name); return v.name; });

// Các bộ luận gốc khác.
for (const [n, a] of [['traditional', { topic: 'career' }], ['twelve', {}], ['detailed', { topic: 'finance' }], ['dossier', {}], ['bazi', {}], ['baziReasoning', {}], ['lifeTopic', { topic: 'love' }], ['ziweiCase', { topic: 'career' }], ['ziweiTwelveCase', {}], ['baziCase', {}], ['schoolsHtml', {}], ['baziLuckHtml', {}], ['readingExtensionsHtml', { topic: 'career' }]])
  run(n, n, { result, ...a }, v => { need(size(v) > 200, 'quá ngắn'); return size(v) + ' ký tự JSON'; });
run('cycleEssay', 'cycleEssay', { result, details: fc.horoscope, topic: 'career' });
run('forecastHtml', 'forecastHtml', { result, details: fc.horoscope, topic: 'career' });
run('hàm không tồn tại', 'khongCo', {}, () => { throw Error('phải báo lỗi'); });
failed--;

print('\n' + (failed === 0 ? 'ALL OK' : failed + ' FAILED') + ' (' + total + ' lượt gọi)');
if (failed) throw Error('failed');
