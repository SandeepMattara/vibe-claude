// KHTN6 — nhận bài nộp và phục vụ giáo viên. Chạy bằng tài khoản giáo viên.
// Không cần đặt Script Properties. ROOT_FOLDER_ID tự tạo lần đầu.
// CLASS_FOLDER_ID (tuỳ chọn): ID thư mục Drive chứa file Excel danh sách lớp.

const PROPS = PropertiesService.getScriptProperties();
const SET_ID_RE = /^[a-z0-9]+_(ly|hoa|sinh)_b\d{2}-b\d{2}_\d{8}(-v\d+)?$/;
const FILE_RE = /^[a-z0-9]+_(ly|hoa|sinh)_\d{9,11}\.json$/;
const MAX_BODY = 300000;
const DEFAULT_CLASS_FOLDER_ID = '1g84rE-mby3j6A7nBxp58GfQWkIoMkziX'; // thư mục "Danh Sach Lop"

function doGet() {
  return out({ ok: true, service: 'khtn6' });
}

function doPost(e) {
  try {
    if (!e.postData || e.postData.contents.length > MAX_BODY) throw new Error('too_large');
    const b = JSON.parse(e.postData.contents);
    return out(handle(b));
  } catch (err) {
    return out({ ok: false, error: String(err.message || err) });
  }
}

function handle(b) {
  switch (b.action) {
    case 'publish': return publish(b.package);
    case 'listActive': return listActive(b.cls);
    case 'getPackage': return { ok: true, package: readJson(packageFile(b.examSetId)) };
    case 'status': return status(b.examSetId, b.fileName);
    case 'submit': return submit(b);
    case 'listSets': return listSets();
    case 'listSubmissions': return listSubmissions(b.examSetId);
    case 'saveGrading': return saveGrading(b);
    case 'listClassFiles': return listClassFiles();
    case 'getClassFile': return getClassFile(b.fileId);
  }
  throw new Error('unknown_action');
}

// ---------- packages ----------
function publish(p) {
  checkSetId(p.examSetId);
  stripAnswers(p);
  writeJson(sub(root(), '_packages'), p.examSetId + '.json', p);
  const active = JSON.parse(PROPS.getProperty('ACTIVE') || '{}');
  active[p.cls + '_' + p.subject] = p.examSetId;
  PROPS.setProperty('ACTIVE', JSON.stringify(active));
  return { ok: true };
}

function stripAnswers(p) {
  (p.exams || []).forEach(function (e) {
    (e.questions || []).forEach(function (q) { delete q.answer; delete q.rubric; });
  });
}

function listActive(cls) {
  const active = JSON.parse(PROPS.getProperty('ACTIVE') || '{}');
  const list = [];
  Object.keys(active).forEach(function (k) {
    if (k.indexOf(cls + '_') !== 0) return;
    try { list.push(meta(readJson(packageFile(active[k])))); } catch (e) {}
  });
  return { ok: true, list: list };
}

function packageFile(id) {
  checkSetId(id);
  const it = sub(root(), '_packages').getFilesByName(id + '.json');
  if (!it.hasNext()) throw new Error('not_found');
  return it.next();
}

function meta(p) {
  return { examSetId: p.examSetId, cls: p.cls, subject: p.subject, from: p.from, to: p.to, durationMin: p.durationMin, title: p.title };
}

// ---------- submissions ----------
function checkNames(setId, fileName) {
  checkSetId(setId);
  if (!FILE_RE.test(fileName)) throw new Error('bad_name');
  const prefix = setId.split('_').slice(0, 2).join('_') + '_';
  if (fileName.indexOf(prefix) !== 0) throw new Error('bad_name');
}

function status(setId, fileName) {
  checkNames(setId, fileName);
  return { ok: true, submitted: sub(root(), setId).getFilesByName(fileName).hasNext() };
}

function submit(b) {
  checkNames(b.examSetId, b.fileName);
  packageFile(b.examSetId);
  const lock = LockService.getScriptLock();
  lock.waitLock(20000);
  try {
    const folder = sub(root(), b.examSetId);
    if (folder.getFilesByName(b.fileName).hasNext()) throw new Error('duplicate');
    const s = b.submission || {};
    const receivedAt = new Date().toISOString();
    writeJson(folder, b.fileName, {
      student: s.student, examSetId: b.examSetId, examId: s.examId,
      startedAt: s.startedAt, submittedAt: s.submittedAt, receivedAt: receivedAt,
      focusLosses: s.focusLosses, locked: !!s.locked, answers: s.answers || {}, grading: null
    });
    return { ok: true, receivedAt: receivedAt };
  } finally {
    lock.releaseLock();
  }
}

function listSets() {
  const sets = [];
  const it = sub(root(), '_packages').getFiles();
  while (it.hasNext()) {
    const p = readJson(it.next());
    const m = meta(p);
    const folders = root().getFoldersByName(p.examSetId);
    m.count = folders.hasNext() ? countFiles(folders.next()) : 0;
    sets.push(m);
  }
  return { ok: true, sets: sets };
}

function listSubmissions(setId) {
  checkSetId(setId);
  const files = [];
  const it = sub(root(), setId).getFiles();
  while (it.hasNext()) {
    const f = it.next();
    if (FILE_RE.test(f.getName())) files.push({ fileName: f.getName(), data: readJson(f) });
  }
  return { ok: true, files: files };
}

function saveGrading(b) {
  checkNames(b.examSetId, b.fileName);
  const it = sub(root(), b.examSetId).getFilesByName(b.fileName);
  if (!it.hasNext()) throw new Error('not_found');
  const f = it.next();
  const data = readJson(f);
  data.grading = b.grading;
  f.setContent(JSON.stringify(data, null, 2));
  return { ok: true };
}

// ---------- Drive helpers ----------
function root() {
  const id = PROPS.getProperty('ROOT_FOLDER_ID');
  if (id) {
    try { return DriveApp.getFolderById(id); } catch (e) {}
  }
  const f = DriveApp.createFolder('KHTN6_BaiNop');
  PROPS.setProperty('ROOT_FOLDER_ID', f.getId());
  return f;
}

function sub(parent, name) {
  const it = parent.getFoldersByName(name);
  return it.hasNext() ? it.next() : parent.createFolder(name);
}

function checkSetId(id) {
  if (!SET_ID_RE.test(String(id))) throw new Error('bad_set_id');
}

function readJson(file) {
  return JSON.parse(file.getBlob().getDataAsString('UTF-8'));
}

function writeJson(folder, name, obj) {
  const it = folder.getFilesByName(name);
  const text = JSON.stringify(obj, null, 2);
  if (it.hasNext()) it.next().setContent(text);
  else folder.createFile(name, text, 'application/json');
}

function countFiles(folder) {
  let n = 0;
  const it = folder.getFiles();
  while (it.hasNext()) { it.next(); n++; }
  return n;
}

function out(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);
}

// ===== Danh sách lớp từ Drive =====
function classFolder() {
  return DriveApp.getFolderById(PROPS.getProperty('CLASS_FOLDER_ID') || DEFAULT_CLASS_FOLDER_ID);
}

function listClassFiles() {
  const it = classFolder().getFiles(), files = [];
  while (it.hasNext()) {
    const f = it.next();
    if (!/\.(xlsx|xls|csv)$/i.test(f.getName()) && f.getMimeType() !== MimeType.GOOGLE_SHEETS) continue;
    files.push({ id: f.getId(), name: f.getName(), modified: f.getLastUpdated().toISOString(), size: f.getSize() });
  }
  files.sort(function (a, b) { return b.modified.localeCompare(a.modified); });
  return { ok: true, files: files };
}

function getClassFile(id) {
  const f = DriveApp.getFileById(id);
  // Chỉ cho lấy file nằm trong thư mục danh sách lớp
  const parents = f.getParents(), folderId = classFolder().getId();
  let inside = false;
  while (parents.hasNext()) if (parents.next().getId() === folderId) inside = true;
  if (!inside) throw new Error('not_in_class_folder');
  let blob = f.getBlob(), name = f.getName();
  if (f.getMimeType() === MimeType.GOOGLE_SHEETS) {
    blob = UrlFetchApp.fetch('https://docs.google.com/spreadsheets/d/' + id + '/export?format=xlsx',
      { headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() } }).getBlob();
    name += '.xlsx';
  }
  return { ok: true, name: name, base64: Utilities.base64Encode(blob.getBytes()) };
}
