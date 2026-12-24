// Dán URL web app Apps Script vào đây sau khi triển khai (xem apps-script/HUONG_DAN.md).
// Để trống = chế độ demo: dữ liệu lưu trong trình duyệt này.
// Giáo viên cũng có thể dán URL trong app (Hướng dẫn kết nối Drive) — lưu ở trình duyệt đó.
const API_URL = localStorage.getItem('api_url') || (typeof CONFIG_API_URL !== 'undefined' ? CONFIG_API_URL : '');

const SET_ID_RE = /^[a-z0-9]+_(ly|hoa|sinh)_b\d{2}-b\d{2}_\d{8}(-v\d+)?$/;
const FILE_RE = /^[a-z0-9]+_(ly|hoa|sinh)_\d{9,11}\.json$/;

async function api(action, data = {}) {
  if (!API_URL) return localApi(action, data);
  const body = { action, ...data };
  const res = await fetch(API_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'text/plain;charset=utf-8' },
    body: JSON.stringify(body)
  });
  const json = await res.json();
  if (!json.ok) throw Object.assign(new Error(json.error || 'server_error'), { names: json.names });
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
  const teacherOnly = ['publish', 'listSets', 'listSubmissions', 'saveGrading', 'listClassFiles', 'getClassFile', 'returnSet'];
  d.returned = d.returned || {};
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
    const sets = Object.keys(d.packages).map(id => ({ ...packageMeta(d.packages[id]), count: Object.keys(d.subs[id] || {}).length, returnedAt: d.returned[id]?.returnedAt || null }));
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
  if (action === 'returnSet') {
    const subs = Object.entries(d.subs[b.examSetId] || {});
    const notDone = subs.filter(([, s]) => !isFullyGraded(s)).map(([, s]) => s.student.name);
    if (!subs.length) return Promise.reject(new Error('no_submissions'));
    if (notDone.length) return Promise.reject(Object.assign(new Error('not_all_graded'), { names: notDone }));
    d.returned[b.examSetId] = { returnedAt: new Date().toISOString(), key: b.key };
    saveMockDrive(d);
    return Promise.resolve({ ok: true, count: subs.length, returnedAt: d.returned[b.examSetId].returnedAt });
  }
  if (action === 'listClassSets') {
    const list = Object.values(d.packages).filter(p => p.cls === b.cls).map(packageMeta);
    return Promise.resolve({ ok: true, list });
  }
  if (action === 'getResult') {
    const s = (d.subs[b.examSetId] || {})[b.fileName], r = d.returned[b.examSetId];
    if (!s) return Promise.resolve({ ok: true, submitted: false });
    if (!r) return Promise.resolve({ ok: true, submitted: true, returned: false });
    return Promise.resolve({ ok: true, submitted: true, returned: true, returnedAt: r.returnedAt, submission: s, package: d.packages[b.examSetId], key: r.key });
  }
  if (action === 'listClassFiles') {
    // Demo: tên các file đang có trong thư mục "Danh Sach Lop" trên Drive của giáo viên
    return Promise.resolve({ ok: true, files: [
      { id: 'demo1', name: 'Danh_sach_hoc_sinh (20).xlsx', modified: '2026-12-24T06:36:41Z' },
      { id: 'demo2', name: 'Danh_sach_hoc_sinh_2.xlsx', modified: '2026-12-24T06:36:41Z' },
      { id: 'demo3', name: 'Danh_sach_hoc_sinh (1).xlsx', modified: '2026-12-24T06:36:41Z' }] });
  }
  if (action === 'getClassFile') return Promise.reject(new Error('demo_drive'));
  return Promise.reject(new Error('unknown_action'));
}

// Bài đã chấm xong: có khối grading và không còn câu nào chưa có điểm (tự luận chưa chấm = null)
function isFullyGraded(s) {
  return !!(s && s.grading && s.grading.perQuestion && Object.values(s.grading.perQuestion).every(v => v !== null && v !== undefined));
}

function packageMeta(p) {
  if (!p) return null;
  return { examSetId: p.examSetId, cls: p.cls, subject: p.subject, from: p.from, to: p.to, durationMin: p.durationMin, title: p.title };
}

const API_ERRORS = {
  duplicate: 'Mã học sinh này đã nộp bài trước đó. Mỗi mã chỉ được nộp 1 lần, hệ thống giữ bài nộp đầu tiên.',
  bad_teacher_code: 'Sai mã giáo viên.',
  demo_drive: 'Chế độ demo: chưa kết nối Apps Script nên chưa tải được file thật từ Drive. Ở màn hình chính giáo viên, bấm “☁️ Kết nối Google Drive” và làm theo 5 bước.',
  not_in_class_folder: 'File không nằm trong thư mục danh sách lớp.',
  bad_name: 'Thông tin lớp/số điện thoại không đúng định dạng.',
  not_found: 'Không tìm thấy đề hoặc bài làm.',
  not_all_graded: 'Còn bài chưa chấm xong (hoặc chưa lưu điểm).',
  no_submissions: 'Bộ đề này chưa có bài nộp nào.'
};
function apiErrorText(err) {
  return API_ERRORS[err.message] || ('Lỗi kết nối: ' + err.message);
}
