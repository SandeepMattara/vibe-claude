// Kiểm tra ngân hàng câu hỏi: node tools/check_bank.js [b01 b02 ...]  (không truyền = cả 55 bài)
// Chuẩn mỗi bài: single 25 (5 khó), multi 10 (3 khó), fill 15 (5 khó), essay 12 (3 khó).
const fs = require('fs'), path = require('path');
const NEED = { single: [25, 5], multi: [10, 3], fill: [15, 5], essay: [12, 3] };
const dir = path.join(__dirname, '..', 'lessons');
const ids = process.argv.slice(2).length ? process.argv.slice(2)
  : fs.readdirSync(dir).filter(f => /^b\d\d\.js$/.test(f)).map(f => f.slice(0, 3)).sort();
let bad = 0;
for (const id of ids) {
  let lesson;
  global.registerLesson = l => { lesson = l; };
  delete require.cache[require.resolve(path.join(dir, id + '.js'))];
  try { require(path.join(dir, id + '.js')); } catch (e) { console.log(id, 'LỖI CÚ PHÁP', e.message); bad++; continue; }
  const errs = [], bank = lesson.bank || [], seen = new Set(), texts = new Set();
  for (const q of bank) {
    const w = m => errs.push(`${q.id}: ${m}`);
    if (!/^b\d\d-q\d{3}$/.test(q.id) || !q.id.startsWith(id + '-')) w('id sai');
    if (seen.has(q.id)) w('trùng id'); seen.add(q.id);
    const t = (q.text || '').trim().toLowerCase();
    if (!t) w('thiếu text'); if (texts.has(t)) w('trùng nội dung câu'); texts.add(t);
    if (![1, 2, 3].includes(q.level)) w('level phải 1/2/3');
    if (!(q.points > 0)) w('thiếu points');
    if (!NEED[q.type]) { w('type sai ' + q.type); continue; }
    if (q.type === 'single' || q.type === 'multi') {
      if (!Array.isArray(q.options) || q.options.length !== 4) w('cần đúng 4 lựa chọn');
      else if (new Set(q.options.map(o => String(o).trim().toLowerCase())).size !== 4) w('lựa chọn trùng nhau');
    }
    if (q.type === 'single' && !(Number.isInteger(q.answer) && q.answer >= 0 && q.answer < 4)) w('answer single phải là số 0-3');
    if (q.type === 'multi') {
      const a = q.answer;
      if (!Array.isArray(a) || a.length < 2 || a.length > 3 || new Set(a).size !== a.length || a.some(x => !Number.isInteger(x) || x < 0 || x > 3)) w('answer multi phải là mảng 2-3 chỉ số khác nhau 0-3');
    }
    if (q.type === 'fill') {
      if (!/_{3,}/.test(q.text)) w('fill cần chỗ trống ___');
      if (!Array.isArray(q.answer) || !q.answer.length || q.answer.some(x => typeof x !== 'string' || x !== x.trim().toLowerCase() || !x)) w('answer fill phải là mảng chuỗi chữ thường');
    }
    if (q.type === 'essay') {
      if (typeof q.answer !== 'string' || q.answer.length < 20) w('essay cần đáp án mẫu');
      if (typeof q.rubric !== 'string' || q.rubric.length < 10) w('essay cần rubric');
    }
  }
  for (const [type, [n, hard]] of Object.entries(NEED)) {
    const qs = bank.filter(q => q.type === type), h = qs.filter(q => q.level === 3).length;
    if (qs.length !== n) errs.push(`${type}: có ${qs.length}, cần ${n}`);
    if (h !== hard) errs.push(`${type}: có ${h} câu khó, cần ${hard}`);
    if (qs.length && !qs.some(q => q.level === 1)) errs.push(`${type}: không có câu dễ`);
  }
  if (errs.length) { bad++; console.log(`✗ ${id} (${bank.length} câu)\n  ` + errs.slice(0, 15).join('\n  ')); }
  else console.log(`✓ ${id} (${bank.length} câu)`);
}
console.log(bad ? `\n${bad}/${ids.length} bài chưa đạt` : `\nTất cả ${ids.length} bài đạt`);
process.exitCode = bad ? 1 : 0;
