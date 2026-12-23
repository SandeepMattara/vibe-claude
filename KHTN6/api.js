// Dán URL web app Apps Script vào đây sau khi triển khai (xem apps-script/HUONG_DAN.md).
// Để trống = chế độ demo: dữ liệu lưu trong trình duyệt này.
const API_URL = '';
const SUBMIT_SECRET = 'khtn6-nop-bai';

const SET_ID_RE = /^[a-z0-9]+_(ly|hoa|sinh)_b\d{2}-b\d{2}_\d{8}(-v\d+)?$/;
const FILE_RE = /^[a-z0-9]+_(ly|hoa|sinh)_\d{9,11}\.json$/;

async function api(action, data = {}) {
  if (!API_URL) return localApi(action, data);
  const body = { action, secret: SUBMIT_SECRET, ...data };
  if (currentUser?.role === 'teacher') body.teacherCode = currentUser.code;
  const res = await fetch(API_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'text/plain;charset=utf-8' },
    body: JSON.stringify(body)
  });
  const json = await res.json();
  if (!json.ok) throw new Error(json.error || 'server_error');
  return json;
}

function isDemoMode() { return !API_URL; }

// ======== Demo server (same contract as apps-script/Code.gs) ========
function mockDrive() {
  return JSON.parse(localStorage.getItem('mock_drive') || '{"packages":{},"active":{},"subs":{}}');
}
function saveMockDrive(d) { localStorage.setItem('mock_drive', JSON.stringify(d)); }

function localApi(action, b) {
  const d = mockDrive();
  const teacherOnly = ['publish', 'listSets', 'listSubmissions', 'saveGrading'];
  if (teacherOnly.includes(action) && currentUser?.role !== 'teacher') return Promise.reject(new Error('bad_teacher_code'));

  if (action === 'publish') {
    const p = b.package;
    if (!SET_ID_RE.test(p.examSetId)) return Promise.reject(new Error('bad_set_id'));
    d.packages[p.examSetId] = p;
    d.active[p.cls + '_' + p.subject] = p.examSetId;
    saveMockDrive(d);
    return Promise.resolve({ ok: true });
  }
  if (action === 'listActive') {
    const list = Object.entries(d.active)
      .filter(([k]) => k.startsWith(b.cls + '_'))
      .map(([, id]) => packageMeta(d.packages[id]))
      .filter(Boolean);
    return Promise.resolve({ ok: true, list });
  }
  if (action === 'getPackage') {
    const p = d.packages[b.examSetId];
    return p ? Promise.resolve({ ok: true, package: p }) : Promise.reject(new Error('not_found'));
  }
  if (action === 'status') {
    return Promise.resolve({ ok: true, submitted: !!(d.subs[b.examSetId] || {})[b.fileName] });
  }
  if (action === 'submit') {
    if (!SET_ID_RE.test(b.examSetId) || !FILE_RE.test(b.fileName)) return Promise.reject(new Error('bad_name'));
    if (!b.fileName.startsWith(b.examSetId.split('_').slice(0, 2).join('_') + '_')) return Promise.reject(new Error('bad_name'));
    if (!d.packages[b.examSetId]) return Promise.reject(new Error('not_found'));
    d.subs[b.examSetId] = d.subs[b.examSetId] || {};
    if (d.subs[b.examSetId][b.fileName]) return Promise.reject(new Error('duplicate'));
    const receivedAt = new Date().toISOString();
    d.subs[b.examSetId][b.fileName] = { ...b.submission, receivedAt, grading: null };
    saveMockDrive(d);
    return Promise.resolve({ ok: true, receivedAt });
  }
  if (action === 'listSets') {
    const sets = Object.keys(d.packages).map(id => ({ ...packageMeta(d.packages[id]), count: Object.keys(d.subs[id] || {}).length }));
    return Promise.resolve({ ok: true, sets });
  }
  if (action === 'listSubmissions') {
    const files = Object.entries(d.subs[b.examSetId] || {}).map(([fileName, data]) => ({ fileName, data }));
    return Promise.resolve({ ok: true, files });
  }
  if (action === 'saveGrading') {
    const s = (d.subs[b.examSetId] || {})[b.fileName];
    if (!s) return Promise.reject(new Error('not_found'));
    s.grading = b.grading;
    saveMockDrive(d);
    return Promise.resolve({ ok: true });
  }
  return Promise.reject(new Error('unknown_action'));
}

function packageMeta(p) {
  if (!p) return null;
  return { examSetId: p.examSetId, cls: p.cls, subject: p.subject, from: p.from, to: p.to, durationMin: p.durationMin, title: p.title };
}

const API_ERRORS = {
  duplicate: 'Mã học sinh này đã nộp bài trước đó. Mỗi mã chỉ được nộp 1 lần, hệ thống giữ bài nộp đầu tiên.',
  bad_secret: 'Sai mã bí mật của ứng dụng. Báo giáo viên kiểm tra cấu hình.',
  bad_teacher_code: 'Sai mã giáo viên.',
  bad_name: 'Thông tin lớp/số điện thoại không đúng định dạng.',
  not_found: 'Không tìm thấy đề hoặc bài làm.'
};
function apiErrorText(err) {
  return API_ERRORS[err.message] || ('Lỗi kết nối: ' + err.message);
}
