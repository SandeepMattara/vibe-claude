// So sánh TuviEngine.makeChart với fixture /api/chart.  jsc tuvi_chart_verify.js -- <bundle> <cases.json> <verbose>
const [bundle, casesPath, verbose] = arguments;
load(bundle);
const cases = JSON.parse(readFile(casesPath));
const IGNORE = new Set(['checksum']);
function diff(a, b, path, out) {
  if (out.length > 400) return;
  if (IGNORE.has(path.split('.').pop())) return;
  if (Array.isArray(a) && Array.isArray(b)) { if (a.length !== b.length) out.push(path + ' độ dài ' + a.length + ' ≠ ' + b.length); for (let i = 0; i < Math.min(a.length, b.length); i++) diff(a[i], b[i], path + '[' + i + ']', out); return; }
  if (a && b && typeof a === 'object' && typeof b === 'object') { for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) { if (IGNORE.has(k)) continue; if (!(k in a)) out.push(path + '.' + k + ' thiếu ở local'); else if (!(k in b)) out.push(path + '.' + k + ' thừa ở local'); else diff(a[k], b[k], path + '.' + k, out); } return; }
  if (a !== b) out.push(path + ': local=' + JSON.stringify(a) + ' api=' + JSON.stringify(b));
}
let pass = 0;
const fieldStats = {};
for (const c of cases) {
  const r = JSON.parse(TuviEngine.call('makeChart', JSON.stringify(c.request)));
  const out = [];
  if (c.status !== 200) { if (r.ok) out.push('API lỗi "' + c.response.error + '" nhưng local trả lá số'); else if (r.error !== c.response.error) out.push('thông báo lỗi khác: local="' + r.error + '" api="' + c.response.error + '"'); }
  else if (!r.ok) out.push('local lỗi: ' + r.error);
  else diff(r.value, c.response, '', out);
  for (const d of out) { const key = d.replace(/\[\d+\]/g, '[]').split(/[: ]/)[0]; fieldStats[key] = (fieldStats[key] || 0) + 1; }
  if (!out.length) pass++;
  print((out.length ? 'DIFF ' : 'OK   ') + c.name + (out.length ? '  (' + out.length + ')' : ''));
  if (out.length && verbose === '1') out.slice(0, 25).forEach(d => print('     ' + d));
}
print('\nKhớp ' + pass + '/' + cases.length + ' ca (bỏ qua checksum).');
const keys = Object.keys(fieldStats).sort((a, b) => fieldStats[b] - fieldStats[a]);
if (keys.length) { print('Trường lệch (số lần):'); keys.slice(0, 30).forEach(k => print('  ' + fieldStats[k] + '  ' + k)); }
if (pass === cases.length) print('PASS ALL');
